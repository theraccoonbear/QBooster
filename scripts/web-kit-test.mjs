// Compares the kit (scripts/web-kit.sh, docs/adr/1728-*.md) with what emcc makes for real programs.
// Called by scripts/web-kit-test.sh.
//
// usage: node scripts/web-kit-test.mjs cases KIT WORK JOBS [LIST]
//          every conformance case, or those in the file LIST, translated by build/qbooster into WORK, compiles at -O0 with the
//          kit's headers only and links with the kit, printing nothing; its module imports nothing the
//          glue lacks and exports everything the glue uses. With another compiler than the image's
//          (QBOOSTER_KIT_LLVM), both make the same module, and the same object by the second compile that the
//          page gives a function of too many locals, byte for byte
//        node scripts/web-kit-test.mjs glue KIT PAGE NAME
//          PAGE is NAME's normal build by scripts/web-build.sh: everything in emcc's own JSPI glue for
//          the program is in the kit's glue, and the program's objects linked with the kit have the
//          read-only data range that emcc wrote into that glue, and the memory limits and stack of the
//          normal module; the kit's compile flags for arithmetic and its runtime are the Makefile's
//        node scripts/web-kit-test.mjs split KIT FILE.c OUT.wasm
//          FILE.c, translated with --split-size, is more than one part, and compiles at -O0 and links
//          into OUT.wasm from one object for each
//        node scripts/web-kit-test.mjs locals KIT FILE.c OUT.wasm
//          FILE.c compiled at -O0 has a function of more locals than V8 accepts, and V8 refuses the module;
//          as the page compiles it, once again with few locals, the module in OUT.wasm is accepted. The
//          number of locals from which it does so is the largest that V8 accepts with any parameters.
//          With another compiler than the image's, both make the same module
//        node scripts/web-kit-test.mjs broken KIT PAGE NAME WORK
//          the checks above find each of a list of breaks made in copies of the kit, and the comparison with
//          the image's compiler finds one that fails, one that prints and ones with another result in each step
//        node scripts/web-kit-test.mjs default KIT FILE.c WORK
//          for broken: that the comparison takes the image's compiler when it is told no other. QBOOSTER_KIT_LLVM
//          has one with other results, which must be found
// Prints one line per finding; exits 0 when there is none.
import { cpSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { basename, dirname, join, resolve } from 'node:path';
import { LLVM, TOOLS, bakedRanges, build, compileAgain, link, readGlue, readManifest, readMemory, readModule, readRange, run, runTool, sha256, useModuleRange, verify } from './web-kit.mjs';
import { LOCALS, mostLocals } from '../tools/web-run/build.mjs';

const lacks = (have, want) => want.filter((x) => !have.includes(x));

function checkModule(glue, m) {
  return [...lacks(glue.imports, m.imports).map((x) => 'the module imports ' + x + ', which the glue lacks'),
    ...m.notFunctions.map((x) => 'the module imports ' + x + ', which is not a function'),
    ...lacks(m.exports, glue.exports).map((x) => 'the module does not export ' + x + ', which the glue uses')];
}

// what is wrong when the image's own compiler does not make the module WASM of the same C
async function asNative(kit, file, wasm, manifest, { tools = LLVM, locals = LOCALS } = {}) {
  const native = wasm + '.native';
  rmSync(native, { force: true });
  const r = await build(kit, native, '-O0', file, manifest, { tools, locals });
  if (r.status !== 0 || r.text)
    return ['the image\'s compiler: status ' + r.status + ': ' + r.text.slice(0, 1000)];
  const same = readFileSync(native).equals(readFileSync(wasm));
  rmSync(native);
  return same ? [] : ['the module is not the one that the image\'s compiler makes'];
}

// the same for the object of the second compile of a C file; work: where the two objects go
async function againAsNative(kit, file, work, manifest, { tools = LLVM } = {}) {
  const objects = [];
  for (const [name, by] of [['own.o', TOOLS], ['native.o', tools]]) {
    const o = join(work, basename(file, '.c') + '.' + name), r = await compileAgain(kit, o, '-O0', file, manifest, { tools: by });
    if (r.status !== 0 || r.text)
      return ['the second compile, ' + name + ': status ' + r.status + ': ' + r.text.slice(0, 1000)];
    objects.push(readFileSync(o));
    rmSync(o);
    rmSync(o + '.bc');
  }
  return objects[0].equals(objects[1]) ? [] : ['the second compile\'s object is not the one that the image\'s compiler makes'];
}

async function cases(kit, work, jobs, list) {
  const all = readdirSync('conformance').filter((f) => f.endsWith('.bas')).map((f) => f.slice(0, -4));
  const names = list ? readFileSync(list, 'utf8').split('\n').filter((l) => l && !l.startsWith('#')) : all;
  console.log('web-kit-test: ' + (list ? 'a sample, ' + names.length + ' of the ' + all.length : 'all ' + all.length) + ' conformance cases');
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
    const bad = checkModule(glue, m);
    if (TOOLS !== LLVM)
      bad.push(...await asNative(kit, c, wasm, manifest), ...await againAsNative(kit, c, work, manifest));
    rmSync(wasm);
    return bad;
  };
  await Promise.all(Array.from({ length: jobs }, async () => {
    for (let n; (n = queue.shift());)
      bad.push(...(await one(n)).map((b) => n + ': ' + b));
  }));
  if (!names.length)
    bad.push('no conformance cases');
  if (!bad.length)
    console.log('web-kit-test: ' + names.length + ' conformance cases compile and link with the kit alone; they use ' +
      used.size + ' of its ' + glue.imports.length + ' imports' +
      (TOOLS !== LLVM ? '; every module, and every object of a second compile, is the one that the image\'s compiler makes' : ''));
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

// what the project builds a program with: make print-cflags and print-libs
const setting = async (what) => {
  const r = await run('make', ['--no-print-directory', '-s', 'TARGET=wasm', 'BACKEND=browser', 'WASM=jspi', what]);
  if (r.status !== 0)
    throw new Error('make ' + what + ': ' + r.text.slice(0, 500));
  return r.text.trim().split(/\s+/);
};
let project;
async function checkSettings(kit) {
  const [cflags, libs] = await (project ||= Promise.all([setting('print-cflags'), setting('print-libs')]));
  const { compile } = readManifest(kit), bad = [];
  // every -f option in order, so that one that is missing, added or overridden shows; emcc adds the exception
  const f = (list) => list.filter((a) => a.startsWith('-f') && a !== '-fignore-exceptions').join(' ');
  if (f(compile) !== f(cflags))
    bad.push('the kit compiles with ' + f(compile) + ', the project with ' + f(cflags));
  bad.push(...lacks(compile, ['-ffp-contract=off', '-fwrapv']).map((x) => 'the kit compiles without ' + x),
    ...compile.filter((a) => a.startsWith('-O')).map((a) => 'the manifest has an optimisation level: ' + a));
  // relaxed SIMD would give the target a fused multiply-add, and no level may use one
  const macros = await runTool(TOOLS, compile[0], [...compile.slice(1).filter((a) => a !== '-c').map((a) => a.replaceAll('{kit}', kit)), '-dM', '-E', '-x', 'c', '/dev/null']);
  if (macros.status !== 0 || !macros.text.includes('__wasm__'))
    bad.push('the kit\'s target is not known: ' + macros.text.slice(0, 500));
  else if (macros.text.includes('__wasm_relaxed_simd__'))
    bad.push('the kit\'s target has relaxed SIMD');
  const runtime = libs.find((a) => a.endsWith('.a'));
  if (!readFileSync(runtime).equals(readFileSync(join(kit, 'lib/libqbrt.a'))))
    bad.push('the kit\'s runtime is not ' + runtime);
  return bad;
}

const page = (dir, name) => ({
  wasm: join(dir, 'jspi', name + '.wasm'),
  text: readFileSync(join(dir, 'jspi', name + '.js'), 'utf8'),
  objects: readdirSync(dir + '.obj/obj-jspi').filter((f) => f.endsWith('.o')).map((f) => join(dir + '.obj/obj-jspi', f)),
});

async function glue(kit, dir, name, work = dir + '.obj') {
  const { text, objects, wasm: normal } = page(dir, name), kitText = readFileSync(join(kit, 'glue/program.js'), 'utf8');
  const bad = [...verify(kit), ...await checkSettings(kit), ...compareGlue(kitText, text, name)];
  const wasm = join(work, 'kit-O2.wasm'), r = await link(kit, wasm, objects);
  if (r.status !== 0 || r.text)
    return [...bad, 'the link printed or failed (' + r.status + '): ' + r.text.slice(0, 1000)];
  const m = await readModule(readFileSync(wasm)), range = await readRange(m), baked = bakedRanges(text);
  bad.push(...checkModule(readGlue(kitText), m));
  if (!baked.length || baked.some((b) => String(b) !== String(range)))
    bad.push('the read-only data is at ' + JSON.stringify(range) + ', emcc has ' + JSON.stringify(baked));
  const memory = await readMemory(m);
  for (const [what, v] of Object.entries(await readMemory(await readModule(readFileSync(normal)))))
    if (memory[what] !== v)
      bad.push('the ' + what + ' is ' + memory[what] + ', in the normal build ' + v);
  if (!bad.length)
    console.log('web-kit-test ' + name + ': emcc\'s glue is in the kit\'s; ' + m.imports.length + ' imports, read-only data at ' + range.join('-'));
  return bad;
}

async function split(kit, file, out) {
  const stem = basename(file, '.c') + '.';
  // counted here from what qbooster wrote, not with the kit's own way to find the parts
  const written = readdirSync(dirname(file)).filter((f) => f.startsWith(stem) && /^\d+\.c$/.test(f.slice(stem.length)));
  if (written.length < 2)
    return ['a split program needs more than one part, ' + file + ' has ' + written.length];
  const r = await build(kit, out, '-O0', file);
  if (r.status !== 0 || r.text)
    return ['status ' + r.status + ': ' + r.text.slice(0, 1000)];
  if (r.objects !== written.length)
    return [written.length + ' parts, but ' + r.objects + ' objects were linked'];
  const bad = checkModule(readGlue(readFileSync(join(kit, 'glue/program.js'), 'utf8')), await readModule(readFileSync(out)));
  if (!bad.length)
    console.log('web-kit-test: ' + file.replace(/^.*\//, '') + ' compiles in ' + written.length + ' parts and links with the kit');
  return bad;
}

// A module with one function that has 1,000 parameters, the most V8 allows, and so many locals
function manyLocals(count) {
  const leb = (n) => (n < 128 ? [n] : [n % 128 + 128, ...leb(n >> 7)]);
  const section = (id, body) => [id, ...leb(body.length), ...body];
  const code = [1, ...leb(count), 0x7f, 0x0b];
  return new Uint8Array([0, 0x61, 0x73, 0x6d, 1, 0, 0, 0, ...section(1, [1, 0x60, ...leb(1000), ...Array(1000).fill(0x7f), 0]),
    ...section(3, [1, 0]), ...section(10, [1, ...leb(code.length), ...code])]);
}

async function locals(kit, file, out) {
  const accepted = (wasm = readFileSync(out)) => WebAssembly.compile(wasm).then(() => 'accepted', String);
  const bad = [];
  if (mostLocals(manyLocals(LOCALS)) !== LOCALS)
    bad.push('a function with ' + LOCALS + ' locals is counted as one with ' + mostLocals(manyLocals(LOCALS)));
  const most = await accepted(manyLocals(LOCALS)), more = await accepted(manyLocals(LOCALS + 1));
  if (most !== 'accepted' || !more.includes('local count too large'))
    bad.push(LOCALS + ' is not the most locals that V8 accepts with 1,000 parameters: ' + most + '; one more: ' + more);
  const plain = await build(kit, out, '-O0', file, undefined, { locals: Infinity });
  if (plain.status !== 0 || plain.text)
    return ['status ' + plain.status + ': ' + plain.text.slice(0, 1000)];
  const refused = await accepted();
  if (!refused.includes('local count too large'))
    bad.push('at -O0 the module should have too many locals: ' + refused);
  const r = await build(kit, out, '-O0', file);
  if (r.status !== 0 || r.text)
    return [...bad, 'status ' + r.status + ': ' + r.text.slice(0, 1000)];
  if (r.again !== 1)
    bad.push('one part should be compiled again, not ' + r.again);
  const now = await accepted();
  if (now !== 'accepted')
    bad.push('compiled again, the module is refused: ' + now);
  if (TOOLS !== LLVM)
    bad.push(...await asNative(kit, file, out, readManifest(kit)));
  if (!bad.length)
    console.log('web-kit-test: ' + basename(file) + ' has too many locals at -O0, and is accepted after a second compile' +
      (TOOLS !== LLVM ? ', as the module that the image\'s compiler makes' : ''));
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
  const js = (from, to) => change('glue/program.js', from, to), manifest = (from, to) => change('manifest.json', from, to);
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
    ['no stack size', manifest(/\s*"-z",\s*"stack-size=\d+",/, ''), 'the start of the stack is'],
    ['a small stack', manifest(/"stack-size=\d+"/, '"stack-size=65536"'), 'the start of the stack is'],
    ['another maximum memory', manifest(/"--max-memory=\d+"/, '"--max-memory=1073741824"'), 'the maximum memory is'],
    ['another initial memory', manifest(/"--initial-memory=\d+"/, '"--initial-memory=67108864"'), 'the initial memory is'],
    ['no wrapping of integers', manifest(/\s*"-fwrapv",/, ''), 'compiles without -fwrapv'],
    ['contracted floating point', manifest('"-ffp-contract=off"', '"-ffp-contract=fast"'), 'compiles without -ffp-contract=off'],
    ['relaxed floating point', manifest('"-fwrapv",', '"-fwrapv", "-ffast-math",'), 'the kit compiles with'],
    ['a target with fused multiply-add', manifest('"-fwrapv",', '"-fwrapv", "-mrelaxed-simd",'), 'the kit\'s target has relaxed SIMD'],
    ['another runtime, with its checksum', (copy) => {
      const lib = readFileSync(join(copy, 'lib/libhtml5.a')), m = readManifest(copy);
      m.files['lib/libqbrt.a'] = { size: lib.length, sha256: sha256(lib) };
      writeFileSync(join(copy, 'lib/libqbrt.a'), lib);
      writeFileSync(join(copy, 'manifest.json'), JSON.stringify(m));
    }, 'the kit\'s runtime is not'],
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
  // the comparison with the image's compiler, with stand-ins for it
  const file = dir + '.obj/' + name + '.c', tools = join(work, 'native'), manifestOf = readManifest(kit);
  const once = join(work, 'once.wasm'), twice = join(work, 'twice.wasm');
  for (const [wasm, locals] of [[once, LOCALS], [twice, 0]]) {
    const own = await build(kit, wasm, '-O0', file, manifestOf, { locals });
    if (own.status !== 0 || own.text || own.again !== (locals ? 0 : 1))
      bad.push('no module to compare: ' + own.again + ' second compiles, ' + own.text.slice(0, 300));
  }
  const compared = {
    module: (by) => asNative(kit, file, once, manifestOf, { tools: by }),
    'module compiled twice': (by) => asNative(kit, file, twice, manifestOf, { tools: by, locals: 0 }),
    'second object': (by) => againAsNative(kit, file, work, manifestOf, { tools: by }),
  };
  const real = 'exec "$real" "$@"', other = (step) => 'case "$*" in *' + step + '*) set -- "$@" ' + (step === '-emit-llvm' ? '-O1' : '-O0') + ' ;; esac; ' + real;
  // the clang and the wasm-ld that stand in for the image's, the comparisons that must find them, and the finding
  const natives = [
    ['the image\'s compiler itself', real, real, Object.keys(compared), ''],
    ['one that fails', 'exit 1', real, Object.keys(compared), ': status 1'],
    ['one that prints', 'echo a note; ' + real, real, Object.keys(compared), ': status 0: a note'],
    ['one with another object', real + ' -O1', real, ['module'], 'the module is not the one'],
    ['one with other intermediate code', other('-emit-llvm'), real, ['module compiled twice', 'second object'], 'is not the one'],
    ['one with another object of it', other('-disable-llvm-passes'), real, ['module compiled twice', 'second object'], 'is not the one'],
    ['one with another linker', real, real + ' --build-id', ['module', 'module compiled twice'], 'the module is not the one'],
  ];
  for (const [what, clang, linker, by, finding] of natives) {
    rmSync(tools, { recursive: true, force: true });
    mkdirSync(tools);
    for (const [tool, script] of [['clang', clang], ['wasm-ld', linker]])
      writeFileSync(join(tools, tool), '#!/bin/sh\nreal=' + join(LLVM, tool) + '\n' + script + '\n', { mode: 0o755 });
    for (const which of by) {
      const found = await compared[which](tools);
      if (finding ? !found.some((f) => f.includes(finding)) : found.length)
        bad.push('the comparison of the ' + which + ' with ' + what + ' says ' + JSON.stringify(found).slice(0, 600));
    }
  }
  // the same when no compiler is named: then the image's is meant, not the one that made the module
  for (const [tool, more] of [['clang', ' -O1'], ['wasm-ld', '']])
    writeFileSync(join(tools, tool), '#!/bin/sh\nexec ' + join(LLVM, tool) + ' "$@"' + more + '\n', { mode: 0o755 });
  const d = await run(process.execPath, [process.argv[1], 'default', kit, file, work], { env: { ...process.env, QBOOSTER_KIT_LLVM: resolve(tools) } });
  if (d.status !== 0)
    bad.push(d.text.slice(0, 600));
  rmSync(tools, { recursive: true, force: true });
  rmSync(copy, { recursive: true, force: true });
  if (glueText !== readFileSync(join(kit, 'glue/program.js'), 'utf8'))
    bad.push('the kit itself was changed');
  if (!bad.length)
    console.log('web-kit-test: each of ' + (breaks.length + 2) + ' breaks of the kit was found, and each of ' + (natives.length - 1) + ' wrong native compilers');
  return bad;
}

async function byDefault(kit, file, work) {
  const wasm = join(work, 'default.wasm'), manifest = readManifest(kit), bad = [];
  const own = await build(kit, wasm, '-O0', file, manifest);
  if (TOOLS === LLVM || own.status !== 0 || own.text)
    return ['no module of another compiler: ' + own.text.slice(0, 300)];
  for (const [what, found] of [['module', await asNative(kit, file, wasm, manifest)], ['second object', await againAsNative(kit, file, work, manifest)]])
    if (!found.some((f) => f.includes('is not the one that the image\'s compiler makes')))
      bad.push('the comparison of the ' + what + ' does not take the image\'s compiler by default: ' + JSON.stringify(found));
  return bad;
}

const [op, ...args] = process.argv.slice(2);
const bad = op === 'cases' && (args.length === 3 || args.length === 4) ? await cases(args[0], args[1], +args[2], args[3])
  : op === 'glue' && args.length === 3 ? await glue(...args)
  : op === 'split' && args.length === 3 ? await split(...args)
  : op === 'locals' && args.length === 3 ? await locals(...args)
  : op === 'broken' && args.length === 4 ? await broken(...args)
  : op === 'default' && args.length === 3 ? await byDefault(...args)
  : ['usage: node scripts/web-kit-test.mjs cases KIT WORK JOBS [LIST] | glue KIT PAGE NAME | split KIT FILE.c OUT.wasm | locals KIT FILE.c OUT.wasm | broken KIT PAGE NAME WORK | default KIT FILE.c WORK'];
for (const b of bad.slice(0, 60))
  console.log('web-kit-test' + (op === 'glue' ? ' ' + args[2] : '') + ': FAIL ' + b);
process.exitCode = bad.length ? 1 : 0;
