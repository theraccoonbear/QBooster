// Compares the kit (scripts/web-kit.sh, docs/adr/1728-*.md) with what emcc makes for real programs.
// Called by scripts/web-kit-test.sh.
//
// usage: node scripts/web-kit-test.mjs cases KIT WORK JOBS
//          every conformance case, translated by build/qbooster into WORK, compiles at -O0 with the
//          kit's headers only and links with the kit, printing nothing; its module imports nothing the
//          glue lacks and exports everything the glue uses
//        node scripts/web-kit-test.mjs glue KIT PAGE NAME
//          PAGE is NAME's normal build by scripts/web-build.sh: everything in emcc's own JSPI glue for
//          the program is in the kit's glue, and the program's objects linked with the kit have the
//          read-only data range that emcc wrote into that glue
//        node scripts/web-kit-test.mjs broken KIT PAGE NAME WORK
//          the checks above find each of a list of breaks made in copies of the kit
// Prints one line per finding; exits 0 when there is none.
import { cpSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { bakedRanges, build, link, readGlue, readManifest, readModule, readRange, run, useModuleRange, verify } from './web-kit.mjs';

const lacks = (have, want) => want.filter((x) => !have.includes(x));

function checkModule(glue, m) {
  return [...lacks(glue.imports, m.imports).map((x) => 'the module imports ' + x + ', which the glue lacks'),
    ...m.notFunctions.map((x) => 'the module imports ' + x + ', which is not a function'),
    ...lacks(m.exports, glue.exports).map((x) => 'the module does not export ' + x + ', which the glue uses')];
}

async function cases(kit, work, jobs) {
  const names = readdirSync('conformance').filter((f) => f.endsWith('.bas')).map((f) => f.slice(0, -4));
  const glue = readGlue(readFileSync(join(kit, 'glue/program.js'), 'utf8')), manifest = readManifest(kit);
  const bad = [], used = new Set(), queue = names.slice();
  work = resolve(work);
  rmSync(work, { recursive: true, force: true });
  mkdirSync(work, { recursive: true });
  const one = async (name) => {
    const c = join(work, name + '.c'), wasm = join(work, name + '.wasm');
    const t = await run(resolve('build/qbooster'), [name + '.bas', '-o', c], { cwd: 'conformance', timeout: 60000 });
    if (t.status !== 0)
      return ['qbooster: ' + t.text.slice(0, 500)];
    const r = await build(kit, wasm, '-O0', c, manifest);
    if (r.status !== 0 || r.text)
      return ['status ' + r.status + ': ' + r.text.slice(0, 1000)];
    const m = await readModule(readFileSync(wasm));
    m.imports.forEach((x) => used.add(x));
    rmSync(wasm);
    return checkModule(glue, m);
  };
  await Promise.all(Array.from({ length: jobs }, async () => {
    for (let n; (n = queue.shift());)
      bad.push(...(await one(n)).map((b) => n + ': ' + b));
  }));
  if (!names.length)
    bad.push('no conformance cases');
  if (!bad.length)
    console.log('web-kit-test: ' + names.length + ' conformance cases compile and link with the kit alone; they use ' +
      used.size + ' of its ' + glue.imports.length + ' imports');
  return bad;
}

// emcc's glue for a program against the kit's
function compareGlue(kitText, emccText, name) {
  const ours = readGlue(kitText);
  // Two things emcc's optimiser simplifies in a program that has no use for them mean the same as the
  // kit's code: a counter nothing changes is written as its value 0, and the table is not kept.
  const theirs = readGlue(useModuleRange(emccText).replaceAll('"' + name + '.wasm"', '"program.wasm"')
    .replace('noExitRuntime||0>0', 'noExitRuntime||runtimeKeepaliveCounter>0')
    .replace(';wasmExports["__indirect_function_table"]}', ';wasmTable=wasmExports["__indirect_function_table"]}'));
  const bad = [];
  for (const list of ['imports', 'exports', 'suspending', 'promising'])
    bad.push(...lacks(ours[list], theirs[list]).map((x) => 'the kit\'s glue lacks "' + x + '" of emcc\'s ' + list));
  // the same code, and the statements that run when the glue is loaded in the same order
  const anywhere = new Set(ours.pieces.map((p) => p.text));
  let at = 0;
  for (const p of theirs.pieces) {
    const i = p.kind === 'code' ? ours.pieces.findIndex((q, n) => n >= at && q.text === p.text) : -1;
    if (i >= 0)
      at = i + 1;
    else if (!anywhere.has(p.text))
      bad.push('the kit\'s glue has no such ' + p.kind + ': ' + p.name);
    else if (p.kind === 'code')
      bad.push('the kit\'s glue has this in another place: ' + p.name);
  }
  return bad;
}

const page = (dir, name) => ({
  text: readFileSync(join(dir, 'jspi', name + '.js'), 'utf8'),
  objects: readdirSync(dir + '.obj/obj-jspi').filter((f) => f.endsWith('.o')).map((f) => join(dir + '.obj/obj-jspi', f)),
});

async function glue(kit, dir, name, work = dir + '.obj') {
  const { text, objects } = page(dir, name), kitText = readFileSync(join(kit, 'glue/program.js'), 'utf8');
  const bad = [...verify(kit), ...compareGlue(kitText, text, name)];
  const wasm = join(work, 'kit-O2.wasm'), r = await link(kit, wasm, objects);
  if (r.status !== 0 || r.text)
    return [...bad, 'the link printed or failed (' + r.status + '): ' + r.text.slice(0, 1000)];
  const m = await readModule(readFileSync(wasm)), range = await readRange(m), baked = bakedRanges(text);
  bad.push(...checkModule(readGlue(kitText), m));
  if (!baked.length || baked.some((b) => String(b) !== String(range)))
    bad.push('the read-only data is at ' + JSON.stringify(range) + ', emcc has ' + JSON.stringify(baked));
  if (!bad.length)
    console.log('web-kit-test ' + name + ': emcc\'s glue is in the kit\'s; ' + m.imports.length + ' imports, read-only data at ' + range.join('-'));
  return bad;
}

async function broken(kit, dir, name, work) {
  const glueText = readFileSync(join(kit, 'glue/program.js'), 'utf8');
  const change = (file, from, to) => (copy) => {
    const f = join(copy, file), a = readFileSync(f, 'utf8'), b = a.replace(from, () => to);
    if (a === b)
      throw new Error('nothing to change in ' + file + ': ' + from);
    writeFileSync(f, b);
  };
  const js = (from, to) => change('glue/program.js', from, to);
  // what is done to the kit, and what a finding must say
  const breaks = [
    ['an import missing from the glue', js('fd_seek:function', 'fd_seek_gone:function'), 'lacks "fd_seek"'],
    ['an export the glue does not name', js(/_qbrt_browser_wait_ms=wasmExports\["qbrt_browser_wait_ms"\];/, ''), 'lacks "qbrt_browser_wait_ms"'],
    ['a promising export missing', js('|qbrt_em_program|', '|'), 'lacks "qbrt_em_program" of emcc\'s promising'],
    ['a suspending import missing', js('_qbrt_plat_ctx_yield.isAsync=true', '0'), 'lacks "qbrt_plat_ctx_yield" of emcc\'s suspending'],
    ['a fixed read-only data range', js(/ptr>=wasmExports\["__rodata_start"\]\.value&&ptr<wasmExports\["__rodata_end"\]\.value/, 'ptr>=1024&&ptr<65536'), 'no such var: UTF8ToString'],
    ['a page function of another version', js('/tmp/qbrt_hidden', '/tmp/hidden'), 'no such'],
    ['a JavaScript symbol missing from the link', change('lib/glue-imports.stub', /^qbrt_browser_js_present:.*\n/m, ''), 'undefined symbol: qbrt_browser_js_present'],
    ['another layout of the memory', change('manifest.json', '--global-base=1024', '--global-base=2048'), 'the read-only data is at'],
    ['an export missing from the link', change('manifest.json', /\s*"--export=setThrew",/, ''), 'does not export setThrew'],
    ['a changed library', (copy) => writeFileSync(join(copy, 'lib/libnoexit.a'), '!<arch>\n'), 'lib/libnoexit.a is not the file of the manifest'],
  ];
  const bad = [];
  for (const [what, make, finding] of breaks) {
    const copy = join(work, 'broken');
    rmSync(copy, { recursive: true, force: true });
    cpSync(kit, copy, { recursive: true });
    make(copy);
    const found = await glue(copy, dir, name, work);
    if (!found.some((f) => f.includes(finding)))
      bad.push('not found: ' + what + ' (' + JSON.stringify(found).slice(0, 600) + ')');
  }
  // a header the kit lacks, and a program that needs more than the glue has
  const copy = join(work, 'broken');
  rmSync(copy, { recursive: true, force: true });
  cpSync(kit, copy, { recursive: true });
  rmSync(join(copy, 'sys/include/compat/string.h'));
  rmSync(join(copy, 'sys/include/string.h'));
  const h = await build(copy, join(work, 'x.wasm'), '-O0', dir + '.obj/' + name + '.c');
  if (h.status === 0 || !h.text.includes("'string.h' file not found"))
    bad.push('not found: a missing header (' + h.text.slice(0, 300) + ')');
  writeFileSync(join(work, 'more.c'), '#include "qbrt.h"\nvoid emscripten_run_script(const char *s);\nvoid qbrt_program(void) { qbrt_gfx_startup(1, 0, 0); emscripten_run_script("0"); }\n');
  const s = await build(kit, join(work, 'x.wasm'), '-O0', join(work, 'more.c'));
  if (s.status === 0 || !s.text.includes('undefined symbol: emscripten_run_script'))
    bad.push('not found: a program that needs an import the glue lacks (' + s.text.slice(0, 300) + ')');
  rmSync(copy, { recursive: true, force: true });
  if (glueText !== readFileSync(join(kit, 'glue/program.js'), 'utf8'))
    bad.push('the kit itself was changed');
  if (!bad.length)
    console.log('web-kit-test: each of ' + (breaks.length + 2) + ' breaks of the kit was found');
  return bad;
}

const [op, ...args] = process.argv.slice(2);
const bad = op === 'cases' && args.length === 3 ? await cases(args[0], args[1], +args[2])
  : op === 'glue' && args.length === 3 ? await glue(...args)
  : op === 'broken' && args.length === 4 ? await broken(...args)
  : ['usage: node scripts/web-kit-test.mjs cases KIT WORK JOBS | glue KIT PAGE NAME | broken KIT PAGE NAME WORK'];
for (const b of bad.slice(0, 60))
  console.log('web-kit-test' + (op === 'glue' ? ' ' + args[2] : '') + ': FAIL ' + b);
process.exitCode = bad.length ? 1 : 0;
