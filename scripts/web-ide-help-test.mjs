// tools/web-ide/help.mjs (docs/adr/1770-*.md) with stand-ins for fetch, the IDE's files and the page's panel. What needs a
// browser or the IDE itself is in the checks help and phonehelp of scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-help-test.mjs
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
import { Help, under } from '../tools/web-ide/help.mjs';

const WIKI = 'https://wiki.example/w', PAGE = WIKI + '/index.php?title=PRINT&action=edit', FILE = '/app/internal/help/curlResponse.txt';
let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
}

// answer: what the wiki does with a request, a function of its options
function page(answer, { limit, renewing = false, wiki = WIKI } = {}) {
  const kept = new Map(), folders = [], shown = [], asked = [];
  globalThis.FS = { mkdirTree: (path) => folders.push(path), writeFile: (path, data) => kept.set(path, [...data]) };
  globalThis.fetch = (address, options) => {
    asked.push({ address, ...options });
    return answer(options);
  };
  const help = new Help({ show: (text) => shown.push(text) }, limit);
  help.asks(renewing, wiki);
  return { help, kept, folders, shown, asked };
}
const says = (...bytes) => async () => new Response(new Uint8Array(bytes));
const silent = ({ signal }) => new Promise((_, failed) => signal.addEventListener('abort', () => failed(signal.reason)));

const tests = {
  'only addresses of the wiki'() {
    for (const [wiki, address, want] of [
      [WIKI, PAGE, true], [WIKI + '/', PAGE, true], ['http://wiki.example/w', PAGE, true], ['https://wiki.example', PAGE, true],
      ['https://wiki.example/w/index.php', PAGE, false], ['https://wiki.example/', PAGE, true],
      [WIKI, 'https://wiki.example/w2/index.php', false], [WIKI, 'https://wiki.example/index.php', false], [WIKI, 'https://wiki.example/w/../x', false],
      [WIKI, 'https://wiki.example/w/%2e%2e/x', false], [WIKI, 'https://wiki.example.org/w/index.php', false], [WIKI, 'https://wiki.example@other.example/w/index.php', false],
      [WIKI, 'https://a:b@wiki.example/w/index.php', false], [WIKI, 'https://wiki.example:444/w/index.php', false],
      [WIKI, 'http://wiki.example/w/index.php', false], [WIKI, 'file:///w/index.php', false], [WIKI, '/w/index.php', false], [WIKI, '', false],
      ['', PAGE, false], ['wiki.example/w', PAGE, false], ['file:///w', 'file:///w/index.php', false]])
      check(`${address} under ${wiki}`, under(wiki, address) !== null, want);
  },

  async 'nothing is asked for another address, nor before the IDE has named its wiki'() {
    const t = page(says(1));
    check('the status', t.help.page('https://other.example/w/index.php', FILE), null);
    check('before', new Help({}).page(PAGE, FILE), null);
    check('asked, kept and shown', [t.asked, [...t.kept], t.shown], [[], [], []]);
  },

  async 'the answer goes into the file as it is'() {
    const t = page(says(0xef, 0xbb, 0xbf, 0xc3, 0xa4, 0xff, 13, 10, 0));
    check('the status', await t.help.page(PAGE, FILE), 0);
    check('the file', [...t.kept], [[FILE, [0xef, 0xbb, 0xbf, 0xc3, 0xa4, 0xff, 13, 10, 0]]]);
    check('its folder', t.folders, ['/app/internal/help']);
    check('nothing is shown', t.shown, []);
    const { signal, ...asked } = t.asked[0];
    check('the request', asked, { address: PAGE, credentials: 'omit', referrerPolicy: 'no-referrer', redirect: 'error' });
    check('it has a limit', signal instanceof AbortSignal, true);
  },

  async 'renewing all pages asks for none'() {
    const t = page(says(1), { renewing: true });
    check('the status', await t.help.page(PAGE, FILE), 1);
    check('asked and kept', [t.asked, [...t.kept]], [[], []]);
    check('it says why', t.shown.map((s) => /^Update All Pages would ask[^]*does nothing here[^]*https:\/\/wiki\.example\/w$/.test(s)), [true]);
    t.help.asks(false, WIKI);
    check('and a page after it', [await t.help.page(PAGE, FILE), t.asked.length], [0, 1]);
  },

  async 'what goes wrong is said, and leaves no file'() {
    for (const [what, answer, want] of [
      ['an error of the server', async () => new Response('x', { status: 503 }), 'the server answered 503'],
      ['no connection', async () => { throw new TypeError('x'); }, 'the connection failed, or the wiki does not let this page read it'],
      ['no answer', silent, 'no answer came in time'],
      ['an answer that stops', async ({ signal }) => ({ ok: true, arrayBuffer: () => silent({ signal }) }), 'no answer came in time']]) {
      const t = page(answer, { limit: 50 });
      check(what, await t.help.page(PAGE, FILE), 1);
      check(what + ': shown', t.shown, [`The help page could not be fetched from the wiki: ${want}.\nThe help is also on the web: ${WIKI}`]);
      check(what + ': kept', [...t.kept], []);
    }
  },

  async 'the pages of one opening have the time limit together'() {
    const t = page(silent, { limit: 200 });
    let start = performance.now();
    await t.help.page(PAGE, FILE);
    const first = performance.now() - start;
    start = performance.now();
    await t.help.page(PAGE, FILE);
    check('the first takes the limit', first > 150, true);
    check('the second no time', performance.now() - start < 100, true);
    await new Promise((done) => setTimeout(done, 1100));
    start = performance.now();
    await t.help.page(PAGE, FILE);
    check('the next opening has a limit of its own', performance.now() - start > 150, true);
  },
};

// AbortSignal.timeout alone does not keep node running
const awake = setInterval(() => {}, 1000);
for (name of Object.keys(tests))
  try {
    await tests[name]();
  } catch (e) {
    check('no exception', e.stack, '');
  }
clearInterval(awake);
console.log(`web-ide-help-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
