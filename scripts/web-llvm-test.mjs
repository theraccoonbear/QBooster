// Compares the two compilers of the page (docs/adr/1728-*.md) in headless Chrome: our own and the interim
// one. Called by scripts/web-llvm-test.sh.
//
// usage: node scripts/web-llvm-test.mjs --chrome BIN --own URL --interim URL --kit KIT [--sss DIR] [NAME...]
//   the URLs serve the two pages; KIT is build/web-kit; DIR SSS's launch tree (scripts/sss-game.sh --root-only)
//
// For each program (or those NAMEd):
//   - our compiler builds it in the page within the page's limits, and the module is, byte for byte, the
//     one that the image's own Clang and LLD make natively of the same C;
//   - it runs, and what it prints is what it prints when built with the interim compiler. The generated
//     program with functions as large as the IDE's (web-llvm-program.mjs), which have too many locals, so that
//     they are compiled twice, is only timed with the interim one, which may not finish it. It must print what
//     a normal build for this machine prints, by cc with the runtime in build/libqbrt.a.
// Then one table: seconds of the first build in a page, of a second one with no part kept, and the memory
// of the tool that used most; and the size of both downloads. Exits 0 when all checks pass.
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, normalize, resolve } from 'node:path';
import { brotliCompressSync, constants, gzipSync } from 'node:zlib';
import { Browser, sleep, until } from './web-cdp.mjs';
import { LLVM, build } from './web-kit.mjs';
import { LIKE_THE_IDE, program } from './web-llvm-program.mjs';

const opt = {}, names = [];
for (let i = 2; i < process.argv.length; i++) {
  if (process.argv[i].startsWith('--'))
    opt[process.argv[i].slice(2)] = process.argv[++i];
  else
    names.push(process.argv[i]);
}
const WORK = 'build/web-llvm-test';
const sha = (data) => createHash('sha256').update(data).digest('hex');

// a program's main file and all that it includes or embeds, by their paths from its directory
function sources(dir, main) {
  const files = {}, add = (name) => {
    if (name in files)
      return;
    files[name] = readFileSync(join(dir, name));
    for (const m of files[name].toString('latin1').matchAll(/^\s*(?:'\s*)?\$(?:INCLUDE|EMBED)\s*:\s*'([^']+)'/gim))
      add([join(dirname(name), m[1]), normalize(m[1])].find((f) => statSync(join(dir, f), { throwIfNoEntry: false })?.isFile()) ?? m[1]);
  };
  add(main);
  return files;
}

const programs = {
  hello: { main: 'hello.bas', files: () => ({ 'hello.bas': '$CONSOLE:ONLY\nPRINT "Hello from BASIC"\nSYSTEM\n' }), run: true },
  deepcable: { main: 'deepcable.bas', files: () => sources('apps/deepcable', 'deepcable.bas') },
  ...opt.sss && { sss: { main: 'sss.bas', files: () => sources(opt.sss, 'sss.bas') } },
  large: { main: 'large.bas', files: () => ({ 'large.bas': program(...LIKE_THE_IDE) }), run: true, only: 'own' },
};

let failed = 0;
const check = (what, ok, detail = '') => {
  console.log(`web-llvm-test ${what}: ${ok ? 'ok' : 'FAIL'}${detail && ' (' + detail + ')'}`);
  failed += !ok;
  return ok;
};

// two builds of a program in a new browser, and its output
async function inPage(url, main, files, run) {
  const browser = await Browser.launch(opt.chrome);
  try {
    const frames = [], page = await browser.page(url, '');
    page.on((m) => m.method === 'Runtime.executionContextCreated' && frames.push(m.params.context));
    const top = (await page.send('Page.getFrameTree')).frameTree.frame.id;
    await until('the page', () => page.eval('!!window.qbrtRun?.builder && document.readyState === "complete"'));
    const given = JSON.stringify(Object.fromEntries(Object.entries(files).map(([n, d]) => [n, Buffer.from(d).toString('base64')])));
    await page.eval(`window.__files = Object.fromEntries(Object.entries(${given}).map(([n, d]) => [n, Uint8Array.from(atob(d), (c) => c.charCodeAt(0))])); 1`);
    // the second build is a new Builder's, which has no part kept from the first
    const once = (anew) => page.eval(`(async () => {
      const files = { ...__files }, start = performance.now(), hex = (d) => [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, '0')).join('');
      if (${anew}) qbrtRun.builder = new qbrtRun.Builder();
      try {
        const b = await qbrtRun.builder.build(${JSON.stringify(main)}, files);
        return { seconds: (performance.now() - start) / 1000, ms: b.ms, memory: b.memory, parts: b.parts, size: b.wasm.length, sha: hex(await crypto.subtle.digest('SHA-256', b.wasm)), text: b.text };
      } catch (e) { return { error: e.kind + ': ' + e.message + ' ' + (e.text ?? '').slice(0, 600) }; } })()`);
    const first = await once(false), again = first.error ? first : await once(true);
    let output;
    if (run && !first.error) {
      await page.eval(`qbrtRun.build(${JSON.stringify(main)}, __files); 1`);
      await until('the program', () => page.eval('["ended", "error"].includes(qbrtRun.state)'), 400000);
      const end = await page.eval('({ state: qbrtRun.state, code: qbrtRun.exitCode, message: document.getElementById("error").textContent })');
      output = end.state !== 'ended' ? 'error: ' + end.message : (await page.send('Runtime.evaluate', {
        expression: 'qbrtPage.output', contextId: frames.findLast((f) => f.auxData.frameId !== top).id, returnByValue: true })).result.value + 'status ' + end.code;
    }
    return { first, again, output };
  } finally {
    await browser.close();
  }
}

rmSync(WORK, { recursive: true, force: true });
const rows = [];
for (const name of names.length ? names : Object.keys(programs)) {
  const { main, files: get, run, only } = programs[name], files = get(), dir = join(WORK, name);
  for (const [n, data] of Object.entries(files)) {
    mkdirSync(dirname(join(dir, n)), { recursive: true });
    writeFileSync(join(dir, n), data);
  }
  // the same translation as in the page, compiled natively
  execFileSync(resolve('build/qbooster'), ['--watchdog', main, '-o', resolve(dir, 'program.c')], { cwd: dir, stdio: 'inherit', timeout: 60000 });
  const wasm = resolve(dir, 'program.wasm'), n = await build(opt.kit, wasm, '-O0', resolve(dir, 'program.c'), undefined, { tools: LLVM });
  if (!check(`${name}: the native build`, n.status === 0 && !n.text, n.text.slice(0, 500)))
    continue;
  let expected;
  if (only) {
    check(`${name}: both its long functions are compiled a second time`, n.again === 2, n.again + ' of ' + n.objects + ' parts');
    const make = (what) => execFileSync('make', ['--no-print-directory', '-s', 'HTTP=none', what], { encoding: 'utf8', timeout: 60000 }).trim().split(/\s+/);
    execFileSync('scripts/cc-program.sh', [join(dir, 'host'), join(dir, 'program.c'), 'cc', ...make('print-cflags'), '-O0', '-Iruntime/core', '--', ...make('print-libs')],
      { stdio: 'inherit', timeout: 600000 });
    expected = execFileSync(join(dir, 'host'), { encoding: 'utf8', timeout: 60000, stdio: ['ignore', 'pipe', 'inherit'] }) + 'status 0';
  }
  const got = {};
  for (const compiler of ['own', 'interim']) {
    const late = sleep(1200000).then(() => { throw new Error('no result after 1200 s'); });
    late.catch(() => {});
    const r = got[compiler] = await Promise.race([inPage(opt[compiler], main, files, run && (compiler === 'own' || !only)), late])
      .catch((e) => ({ first: { error: e.message }, again: { error: e.message } }));
    rows.push([name, compiler, r]);
    if (compiler === 'own' || !only)
      check(`${name}: ${compiler} builds it`, !r.first.error && !r.again.error && !r.first.text, r.first.error || r.again.error || r.first.text);
  }
  check(`${name}: our module is the native one`, got.own.first.sha === sha(readFileSync(wasm)), `${got.own.first.size} bytes, natively ${statSync(wasm).size}`);
  if (run)
    check(`${name}: it runs`, /status 0$/.test(got.own.output) && got.own.output === (expected ?? got.interim.output), JSON.stringify(got.own.output)?.slice(0, 300) + (expected ? ', a normal build: ' + JSON.stringify(expected).slice(0, 300) : ''));
}

const mb = (n) => (n / 1e6).toFixed(1), s = (n) => (n / 1000).toFixed(1);
console.log('\n| program | compiler | first build, with download | second: translate | compile | link | memory |\n|---|---|---|---|---|---|---|');
for (const [name, compiler, { first, again }] of rows)
  console.log(`| ${name} | ${compiler} | ` + (first.error ? first.error.split('\n')[0].slice(0, 160) + ' | | | | |'
    : `${first.seconds.toFixed(1)} s | ${s(again.ms.translate)} s | ${s(again.ms.compile)} s | ${s(again.ms.link)} s | ${mb(Math.max(first.memory, again.memory))} MB |`));
console.log('\n| compiler | files | plain | gzip -9 | brotli -11 |\n|---|---|---|---|---|');
for (const compiler of ['own', 'interim']) {
  const list = Object.keys((await (await fetch(new URL('files.json', opt[compiler]))).json()).files).filter((f) => f.startsWith('clang/'));
  const sum = [0, 0, 0];
  for (const f of list) {
    const data = Buffer.from(await (await fetch(new URL(f, opt[compiler]))).arrayBuffer());
    sum[0] += data.length;
    sum[1] += gzipSync(data, { level: 9 }).length;
    sum[2] += brotliCompressSync(data, { params: { [constants.BROTLI_PARAM_QUALITY]: 11, [constants.BROTLI_PARAM_LGWIN]: 24, [constants.BROTLI_PARAM_SIZE_HINT]: data.length } }).length;
  }
  console.log(`| ${compiler} | ${list.length} | ${sum.map((n) => mb(n) + ' MB').join(' | ')} |`);
}
console.log(`web-llvm-test: ${failed ? failed + ' failed' : 'all passed'}`);
process.exit(failed ? 1 : 0);
