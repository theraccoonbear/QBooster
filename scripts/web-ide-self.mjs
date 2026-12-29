// The IDE's own source, built by the Builder and the compiler of its page in headless Chrome (docs/adr/1728-*.md): the
// largest program there is for them. Called by scripts/web-ide-test.sh, which then uses the IDE that was built.
//
// usage: node scripts/web-ide-self.mjs --chrome BIN --url URL --tree DIR --out DIR
//   URL    serves the page (build/web-ide/page), whose run/ has the Builder
//   DIR    the source with the insertions (build/web-ide/tree); of its source/ and internal/ every file is given
//   OUT    gets qb64pe.wasm and qb64pe.js
// Prints times, sizes and kinds of failures, and of a tool's text only what scripts/web-ide-log.mjs lets
// through: CI's logs are public, and the tools quote the source.
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';
import { Browser, until } from './web-cdp.mjs';

const opt = {};
for (let i = 2; i < process.argv.length; i += 2)
  opt[process.argv[i].slice(2)] = process.argv[i + 1];
if (!opt.chrome || !opt.url || !opt.tree || !opt.out) {
  console.error('usage: node scripts/web-ide-self.mjs --chrome BIN --url URL --tree DIR --out DIR');
  process.exit(2);
}
const files = {};
for (const e of readdirSync(opt.tree, { recursive: true, withFileTypes: true }))
  if (e.isFile())
    files['/ide/' + relative(opt.tree, join(e.parentPath, e.name))] = readFileSync(join(e.parentPath, e.name)).toString('base64');
mkdirSync(opt.out, { recursive: true });

const browser = await Browser.launch(opt.chrome);
let failed = 1;
try {
  // a page of this origin that starts nothing
  const page = await browser.page(opt.url + 'credits.html');
  await until('the page', () => page.eval('location.protocol === "http:" && document.readyState === "complete"').catch(() => false));
  const r = await page.eval(`(async () => {
    const files = Object.fromEntries(Object.entries(${JSON.stringify(files)}).map(([path, data]) => [path, Uint8Array.from(atob(data), (c) => c.charCodeAt(0))]));
    const { Builder } = await import(new URL('run/build.mjs', location.href)), start = performance.now();
    try {
      const { wasm, glue, ...built } = await new Builder().build('/ide/source/qb64pe.bas', files);
      const text = (bytes) => { let s = ''; for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768)); return btoa(s); };
      return { seconds: (performance.now() - start) / 1000, built, valid: WebAssembly.validate(wasm), wasm: text(wasm), glue: text(glue) };
    } catch (e) { return { kind: e.kind ?? 'exception', part: e.part ?? '', text: e.text ?? '' }; }
  })()`);
  const said = (text) => {
    writeFileSync(join(opt.out, 'said.log'), text);
    return execFileSync('node', ['scripts/web-ide-log.mjs', join(opt.out, 'said.log')], { encoding: 'utf8' }).trim();
  };
  if (!r.built) {
    console.log(`web-ide-self: FAIL the build: ${r.kind} ${r.part}\n${said(r.text)}`);
  } else {
    const { parts, ms, memory, text } = r.built, wasm = Buffer.from(r.wasm, 'base64');
    writeFileSync(join(opt.out, 'qb64pe.wasm'), wasm);
    writeFileSync(join(opt.out, 'qb64pe.js'), Buffer.from(r.glue, 'base64'));
    const ok = r.valid && !text && parts > 1;
    failed = ok ? 0 : 1;
    console.log(`web-ide-self: ${ok ? 'ok' : 'FAIL'} ${r.seconds.toFixed(1)} s (${Object.entries(ms).map(([step, t]) => step + ' ' + (t / 1000).toFixed(1)).join(', ')}), ${parts} parts, ${wasm.length} bytes, largest tool ${Math.round(memory / 1e6)} MB${r.valid ? '' : ', the browser refuses the module'}${text ? '\n' + said(text) : ''}`);
  }
} catch (e) {
  // an exception can quote what it was given
  console.log('web-ide-self: FAIL ' + String(e.message).split('\n')[0].slice(0, 100));
} finally {
  await browser.close();
}
process.exit(failed);
