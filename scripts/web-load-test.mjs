// Whether a page says what is wrong when one of its files does not come, in headless Chrome
// (docs/adr/1066-*.md): for each file that the page loads until its program can start, and each kind of harm of
// scripts/web-faults.mjs.
//
// usage: node scripts/web-load-test.mjs --chrome BIN --url URL [--path PATH] [--name NAME] [--want N] [--query Q] [--old 1]
//   URL    the server's root, and PATH the page on it (scripts/web-build.sh, or the site's apps/ide/, whose
//          button is pressed)
//   --want N  how many files the page has to load, its index.html not among them
//   --old 1   also the page's index.html from before it had a loader, which a browser may have kept
//
// The files are those that an undisturbed load asks for, so a new one is tested too. For each: harmed once, the
// page starts all the same; harmed every time, a message names the file, with a Reload button that works; and a
// slow file is waited for, though it takes longer than the limit on time without progress. The page's limit is
// short here (window.qbrtPatience). Prints a line per file; exits 0 when all pass.
import { Browser, sleep, until } from './web-cdp.mjs';
import { Faults, KINDS } from './web-faults.mjs';

const opt = { path: '', name: 'page', query: '' };
for (let i = 2; i < process.argv.length; i += 2)
  opt[process.argv[i].slice(2)] = process.argv[i + 1];
if (!opt.chrome || !opt.url) {
  console.error('usage: web-load-test.mjs --chrome BIN --url URL [--path PATH] [--name NAME] [--want N] [--query Q]');
  process.exit(2);
}
const PATIENCE = 1500;
const REASONS = { missing: /the server answered 404/, refused: /the connection failed/, cut: /the connection failed/, silent: /nothing came for 2 seconds/, stuck: /nothing came for 2 seconds/ };

const faults = await Faults.start(opt.url);
const browser = await Browser.launch(opt.chrome);
const LOOK = `({ phase: window.qbrtPage?.phase ?? '', open: document.getElementById('open')?.disabled === false,
  text: (document.getElementById('message') ?? document.getElementById('status'))?.textContent ?? '',
  reload: !!document.getElementById('reload')?.offsetWidth })`;

// the page, until it is ready or says that it is not
async function visit(patience = PATIENCE) {
  const page = await browser.page(faults.url + opt.path + opt.query, `window.qbrtPatience = ${patience};`);
  const start = Date.now();
  // what it says after 30 s is the result too: a page that waits for ever
  let look;
  await until('the page', async () => {
    // nothing can be asked while one document takes the place of another
    look = await page.eval(LOOK).catch(() => null);
    if (look?.open)
      await page.eval('document.getElementById("open").click()');
    return look && (look.phase === 'ready' || look.reload);
  }, 30000, 20).catch(() => {});
  look ??= { phase: '', text: '', reload: false };
  // the tab may be gone before it has answered that it goes
  const close = () => new Promise((done) => {
    page.ws.addEventListener('close', done);
    page.send('Page.close').then(done, done);
  }).then(() => page.close());
  return { page, look, ms: Date.now() - start, close };
}

let failed = 0;
const fail = (what) => { failed++; console.log(`web-load-test ${opt.name}: FAIL ${what}`); };
const first = await visit();
if (first.look.phase !== 'ready')
  fail('without any harm: ' + first.look.text);
await first.close();
const own = '/' + opt.path;
const files = [...new Set(faults.asked)].filter((p) => p !== own && !p.endsWith('/favicon.ico'));
if (!files.length || opt.want && files.length !== +opt.want)
  fail(`it loads ${files.length} files, not ${opt.want}: ${files.join(' ')}`);

for (const path of files) {
  const file = path.split('/').pop(), said = new Set(), before = failed;
  for (const kind of Object.keys(KINDS)) {
    if (kind === 'slow') {
      // up to eight parts, each well within the limit, and all of them over it
      faults.harm(path, kind, 1, { gap: 300 });
      const v = await visit(1200);
      if (v.look.phase !== 'ready' || v.ms < 1250)
        fail(`${file}, ${KINDS[kind]}: ${JSON.stringify(v.look)} after ${v.ms} ms`);
      await v.close();
      continue;
    }
    faults.harm(path, kind, 1);
    const one = await visit();
    if (one.look.phase !== 'ready' || faults.times)
      fail(`${file}, once ${KINDS[kind]}: ${JSON.stringify(one.look)}`);
    await one.close();
    faults.harm(path, kind, 1000);
    const { page, look, close } = await visit();
    said.add(look.text);
    // the start page speaks of the IDE, as it loads nothing else
    if (look.phase === 'ready' || !look.reload || !REASONS[kind].test(look.text) || !/reload the page/i.test(look.text) || !(look.text.includes(file) || /^Cannot load the IDE: /.test(look.text)))
      fail(`${file}, always ${KINDS[kind]}: ${JSON.stringify(look)}`);
    if (1000 - faults.times !== 2)
      fail(`${file}, always ${KINDS[kind]}: ${1000 - faults.times} requests, not 2`);
    faults.harm('', '', 0);
    if (kind === 'missing') {
      await page.eval('window.__old = 1; document.getElementById("reload").click()').catch(() => {});
      await until('the page after Reload', async () => {
        const after = await page.eval(`!window.__old && ${LOOK}`).catch(() => null);
        if (after?.open)
          await page.eval('document.getElementById("open").click()');
        return after?.phase === 'ready';
      }).catch((e) => fail(`${file}: ${e.message}`));
    }
    await close();
  }
  if (file.endsWith('.mjs')) {
    // there for the page, and then not for the browser's import
    faults.harm(path, 'silent', 1000, { skip: 1 });
    const { look, close } = await visit();
    if (!/^Cannot load \S+\.mjs\. Check the connection, then reload the page\.$/.test(look.text) || !look.reload)
      fail(`${file}, silent for the import: ${JSON.stringify(look)}`);
    await close();
    faults.harm('', '', 0);
  }
  if (failed === before)
    console.log(`web-load-test ${opt.name}: ok ${file}: ${[...said][0]}`);
}
if (opt.old) {
  const now = await (await fetch(new URL(opt.path, opt.url))).text();
  const old = now.replace(/<template id="scripts">|<\/template>/g, '').replace(/<script>[^]*?<\/script>/, '');
  if (/qbrtLoad\(/.test(old) || !/<script src="page\.js">/.test(old))
    fail('cannot make an old page of this one');
  faults.instead[own] = Buffer.from(old);
  faults.asked.length = 0;
  const { look, close } = await visit();
  // the old one, the one that page.js asks for, and that of the reload
  const pages = faults.asked.filter((p) => p === own).length;
  if (look.phase !== 'ready' || pages !== 3)
    fail(`with an old page: ${JSON.stringify(look)}, asked for ${pages} times`);
  else
    console.log(`web-load-test ${opt.name}: ok an old index.html`);
  await close();
}
await browser.close();
faults.close();
console.log(`web-load-test ${opt.name}: ${failed ? failed + ' failed' : files.length + ' files ok'}`);
process.exit(failed ? 1 : 0);
