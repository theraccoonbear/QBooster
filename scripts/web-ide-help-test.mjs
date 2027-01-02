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
  // as the panel: tell() is below what is there, show() was in place of it
  const help = new Help({ tell: (text) => shown.push(text), show: (text) => shown.splice(0, Infinity, text) }, limit);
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
      ['an answer that stops', async ({ signal }) => new Response(new ReadableStream({ start(c) { c.enqueue(new Uint8Array(9)); signal.addEventListener('abort', () => c.error(signal.reason)); } })), 'no answer came in time'],
      ['an answer without a body', async () => new Response(null, { status: 204 }), 'the server answered 204'],
      ['an answer one byte too long', async () => new Response(new Uint8Array(4 * 1024 * 1024 + 1)), 'the answer is longer than 4 MB']]) {
      const t = page(answer, { limit: 50 });
      check(what, await t.help.page(PAGE, FILE), 1);
      check(what + ': shown', t.shown, [`The help page could not be fetched from the wiki: ${want}.\nThe help is also on the web: ${WIKI}`]);
      check(what + ': kept', [...t.kept], []);
    }
  },

  async 'a message that is open stays'() {
    for (const renewing of [false, true]) {
      const t = page(async () => new Response('x', { status: 503 }), { renewing });
      t.shown.push('There was another a.bas here. It is kept as a-copy1.bas.');
      await t.help.page(PAGE, FILE);
      check(renewing ? 'Update All Pages' : 'a page that fails', [t.shown.length, t.shown[0]], [2, 'There was another a.bas here. It is kept as a-copy1.bas.']);
    }
  },

  async 'an answer is not read further than its longest length'() {
    let given = 0, stopped = false;
    const t = page(async () => new Response(new ReadableStream({ pull(c) { given++; c.enqueue(new Uint8Array(1 << 20)); }, cancel() { stopped = true; } })));
    check('the status', await t.help.page(PAGE, FILE), 1);
    check('parts of 1 MB', given >= 5 && given <= 8, true);
    check('the rest is refused', stopped, true);
    const most = page(async () => new Response(new Uint8Array(4 << 20)));
    check('the longest', [await most.help.page(PAGE, FILE), most.kept.get(FILE)?.length], [0, 4 << 20]);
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
    globalThis.fetch = says(1);
    check('a page opened by a press at once after it comes', (t.help.pressed(), await t.help.page(PAGE, FILE)), 0);
    globalThis.fetch = (_, options) => silent(options);
    t.help.pressed();
    const pressed = t.help.page(PAGE, FILE);
    t.help.pressed();
    start = performance.now();
    await pressed;
    check('what is opened after a press has a limit of its own', performance.now() - start > 150, true);
    start = performance.now();
    await t.help.page(PAGE, FILE);
    check('a press during the wait gives none', performance.now() - start < 100, true);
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
