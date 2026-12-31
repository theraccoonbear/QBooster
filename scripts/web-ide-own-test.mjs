// tools/web-ide/own.mjs and standins.mjs (docs/adr/1929-*.md) with made-up files in place of the IDE's source, and stand-ins
// for the host that has it, for the IDE's file system and for the page. What needs a browser or the IDE is in the check own
// of scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-own-test.mjs
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
import { createHash } from 'node:crypto';
import { FILES } from '../tools/web-ide/own-files.mjs';
import { STANDINS, replacer } from '../tools/web-ide/standins.mjs';

const PLACE = '/home/web_user/qb64pe-4.5.0/source/', FLAG = '/app/internal/temp/web-ide.open';
let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
}
const bytes = (text) => Uint8Array.from(text, (c) => c.charCodeAt(0)), string = (data) => String.fromCharCode(...data);

name = 'the list';
check('files', Object.keys(FILES).length, 40);
check('bytes', Object.values(FILES).reduce((sum, [size]) => sum + size, 0), 2662480);
check('plain paths, sizes and sums', Object.entries(FILES).filter(([path, [size, sum]]) => !/^([a-z0-9_-]+\/)*[a-z0-9_]+\.(bas|bi|bm|ico)$/i.test(path) || !(size > 0) || !/^[0-9a-f]{64}$/.test(sum)), []);

// eight files, more than are fetched at once
const SOURCE = { 'qb64pe.bas': 'main', 'ide/a.bas': 'a\xe9', 'ide/b.bi': 'b' };
for (let n = 1; n < 6; n++)
  SOURCE[`utilities/${n}.bas`] = 'file ' + n;
for (const path in FILES)
  delete FILES[path];
for (const [path, text] of Object.entries(SOURCE))
  FILES[path] = [text.length, createHash('sha256').update(bytes(text)).digest('hex')];
const { Own } = await import('../tools/web-ide/own.mjs');
const { Files } = await import('../tools/web-ide/files.mjs');

// host(path, options, n): the answer for the nth request of the file: a text, a status, or an exception
function page(files = {}, host = (path) => SOURCE[path]) {
  const kept = new Map(Object.entries({ '/app/settings/config.ini': 'config', '/app/internal/support/x/y.bi': 'y', '/app/internal/c/z.txt': 'z', ...files }).map(([path, text]) => [path, bytes(text)]));
  const folders = () => new Set([...kept.keys()].flatMap((path) => path.split('/').slice(1, -1).map((_, n, all) => '/' + all.slice(0, n + 1).join('/'))));
  const t = { kept, told: [], moved: [], requests: [], boxes: [], loading: [], loaded: 0 };
  globalThis.FS = {
    cwd: () => '/app',
    analyzePath: (path) => ({ exists: kept.has(path) || folders().has(path) }),
    stat: (path) => ({ mode: kept.has(path) }),
    isFile: (mode) => mode,
    isDir: (mode) => !mode,
    mkdirTree() {},
    readdir: (path) => ['.', '..', ...new Set([...kept.keys(), ...folders()].filter((p) => p.startsWith(path + '/')).map((p) => p.slice(path.length + 1).split('/')[0]))],
    readFile: (path) => kept.get(path).slice(),
    writeFile: (path, data) => kept.set(path, typeof data === 'string' ? bytes(data) : data.slice()),
    rename(from, to) {
      kept.set(to, kept.get(from));
      kept.delete(from);
    },
  };
  globalThis.Module = { qbrtState: () => ({ storage: { dirs: ['/home/web_user'] } }) };
  globalThis.window = { qbrtPage: { phase: 'running' } };
  globalThis.qbrtOwnSource = 'http://host.test/source/';
  globalThis.fetch = async (url, options) => {
    const path = url.slice(qbrtOwnSource.length);
    t.requests.push({ url, options });
    const answer = await host(path, options, t.requests.filter((r) => r.url === url).length);
    return typeof answer === 'number' ? new Response('no', { status: answer }) : new Response(bytes(answer));
  };
  const panel = {
    busy: false,
    tell: (text) => t.told.push(text),
    failed: (what, e) => t.told.push(what + ': ' + e.stack),
    loading: (text) => t.loading.push(text),
    loaded: () => t.loaded++,
    withdraw: (text) => { t.told = t.told.filter((l) => l !== text); },
    offer(text, buttons, closed) {
      const box = { text, buttons };
      t.boxes.push(box);
      return () => {
        t.boxes.splice(t.boxes.indexOf(box), 1);
        closed();
      };
    },
  };
  const files_ = new Files(panel, { placed() {}, moved: (...paths) => t.moved.push(paths) });
  files_.start();
  const own = new Own(panel, files_);
  own.start();
  return Object.assign(t, {
    own,
    async press(button) {
      const before = t.loaded;
      t.boxes[0].buttons[button]();
      if (button !== 'Open')
        await t.until(() => t.loaded > before);
      await new Promise((done) => setImmediate(done));
    },
    async until(what) {
      for (let n = 0; n < 2000 && !what(); n++)
        await new Promise((done) => setTimeout(done, 1));
    },
    opens: () => (kept.has(FLAG) ? string(kept.get(FLAG)) : null),
    source: () => Object.fromEntries([...kept].filter(([path]) => path.startsWith(PLACE)).map(([path, data]) => [path.slice(PLACE.length), string(data)]).sort()),
    place: () => files_.place(PLACE + 'qb64pe.bas'),
  });
}
const all = Object.fromEntries(Object.entries(SOURCE).sort());
const there = (more = {}) => Object.fromEntries(Object.entries({ ...SOURCE, ...more }).map(([path, text]) => [PLACE + path, text]));

const tests = {
  async 'nothing is fetched before Load, and all of it after'() {
    const t = page();
    await t.own.ask();
    check('requests', t.requests.length, 0);
    check('one box', t.boxes.length, 1);
    for (const what of [/raw\.githubusercontent\.com/, /8 files/, /says nothing about you/, /sees what every site sees: your network address, the name of this site, and which browser you have, with its languages\./, /18 words/, /not quite the unchanged program/, /about half a minute/, /2\.5 GB/, /a phone may not/, /cannot run programs itself/])
      check('the box says ' + what, what.test(t.boxes[0].text), true);
    check('the buttons', Object.keys(t.boxes[0].buttons), ['Load']);
    await t.own.ask();
    check('one box after another press', t.boxes.length, 1);
    await t.press('Load');
    check('the files', t.source(), all);
    check('the IDE opens', t.opens(), PLACE + 'qb64pe.bas\n');
    check('no box', [t.boxes.length, t.told], [0, []]);
    check('each once', t.requests.map((r) => r.url).sort(), Object.keys(SOURCE).map((path) => 'http://host.test/source/' + path).sort());
    check('without cookies or the address of the page', t.requests.every(({ options: o }) => o.credentials === 'omit' && o.referrerPolicy === 'no-referrer' && o.redirect === 'error' && !o.headers && !o.method && !o.body), true);
    check('what is under way', [t.loading[0], t.loading.at(-1)], ["Loading the IDE's source: 0 of 8 files", "Loading the IDE's source: 8 of 8 files"]);
    t.place();
    check('the files after the IDE has taken it', t.source(), all);
    t.requests.length = 0;
    t.kept.delete(FLAG);
    await t.own.ask();
    check('the next press opens it at once', [t.requests.length, t.boxes.length, t.opens()], [0, 0, PLACE + 'qb64pe.bas\n']);
  },

  async 'a file that does not come, or a wrong one: nothing is written'() {
    for (const [what, answer, said] of [
      ['missing', () => 404, /^Cannot download ide\/b\.bi: the server answered 404\. The IDE's source was not loaded, and nothing was changed\.$/],
      ['the host is not there', () => { throw new TypeError('Failed to fetch'); }, /^Cannot download ide\/b\.bi: the connection failed\. /],
      ['another content', () => 'x', /^ide\/b\.bi is not the file of QB64-PE 4\.5\.0: its checksum differs\. /],
      ['more', () => 'b\n', /^ide\/b\.bi is not the file .*: its checksum differs\. /],
      ['nothing', () => '', /^ide\/b\.bi is not the file .*: its checksum differs\. /],
    ]) {
      const mine = { [PLACE + 'ide/a.bas']: 'mine', '/home/web_user/my.bas': 'mine too' };
      const t = page(mine, (path) => (path === 'ide/b.bi' ? answer() : SOURCE[path]));
      const before = [...t.kept];
      await t.own.ask();
      await t.press('Load');
      check(what + ': told', [t.told.length, said.test(t.told[0])], [1, true]);
      check(what + ': the files', [...t.kept], before);
      check(what + ': asked for twice, the second time past the cache', t.requests.filter((r) => /b\.bi/.test(r.url)).map((r) => r.options.cache), ['default', 'reload']);
    }
  },

  async 'a file that comes at the second try'() {
    const t = page({}, (path, options, n) => (path === 'ide/b.bi' && n === 1 ? 'damaged' : SOURCE[path]));
    await t.own.ask();
    await t.press('Load');
    check('the files', [t.source(), t.told], [all, []]);
  },

  async 'what was told about a load that failed is gone when the next one begins'() {
    const t = page({}, (path, options, n) => (path === 'ide/b.bi' && n < 3 ? 404 : SOURCE[path]));
    await t.own.ask();
    await t.press('Load');
    check('told', t.told.length, 1);
    t.told.unshift('something else');
    await t.own.ask();
    await t.press('Load');
    check('the files, and what is still told', [t.source(), t.told], [all, ['something else']]);
  },

  async 'a host that says nothing, and Stop'() {
    const silent = (path, options) => (path === 'ide/b.bi' ? new Promise((_, no) => options.signal.addEventListener('abort', () => no(options.signal.reason))) : SOURCE[path]);
    let t = page({}, silent);
    globalThis.qbrtPatience = 50;
    await t.own.ask();
    await t.press('Load');
    delete globalThis.qbrtPatience;
    check('told', [t.told.length, /^Cannot download ide\/b\.bi: not all of it came in 0 seconds\. /.test(t.told[0])], [1, true]);
    check('the files', t.source(), {});
    t = page({}, silent);
    check('nothing to stop', t.own.stop(), false);
    await t.own.ask();
    const end = t.press('Load');
    await t.until(() => t.loading.some((l) => /7 of 8/.test(l)));
    await t.own.ask();
    check('no second box while it loads', t.boxes.length, 0);
    check('stopped', t.own.stop(), true);
    await end;
    check('after Stop', [t.source(), t.told, t.opens()], [{}, [], null]);
    check('nothing to stop any more', t.own.stop(), false);
  },

  async 'what the person has changed stays'() {
    const t = page(there({ 'ide/a.bas': 'mine', 'qb64pe.bas': 'my main' }));
    await t.own.ask();
    check('the box', [/You have changed 2 files: qb64pe\.bas, ide\/a\.bas\./.test(t.boxes[0].text), Object.keys(t.boxes[0].buttons)], [true, ['Open', 'Load the originals']]);
    await t.press('Open');
    t.place();
    check('Open changes nothing', [t.source(), t.requests.length, t.opens()], [{ ...all, 'ide/a.bas': 'mine', 'qb64pe.bas': 'my main' }, 0, PLACE + 'qb64pe.bas\n']);
    t.kept.delete(FLAG);
    await t.own.ask();
    await t.press('Load the originals');
    check('only these are fetched', t.requests.map((r) => r.url.split('/source/')[1]).sort(), ['ide/a.bas', 'qb64pe.bas']);
    check('they wait for the answer of the IDE', [t.source()['qb64pe.bas'], t.source()['ide/a.bas'], t.told], ['my main', 'mine', []]);
    t.place();
    check('the files', t.source(), Object.fromEntries(Object.entries({ ...all, 'ide/a-copy1.bas': 'mine', 'qb64pe-copy1.bas': 'my main' }).sort()));
    check('told', t.told.map((l) => l.includes('is kept as')), [true, true]);
    check('and what keeps the unsaved text knows', t.moved, [[PLACE + 'ide/a.bas', PLACE + 'ide/a-copy1.bas'], [PLACE + 'qb64pe.bas', PLACE + 'qb64pe-copy1.bas']]);
  },

  async 'the originals, and Cancel at the question of the IDE'() {
    const files = there({ 'ide/a.bas': 'mine', 'qb64pe.bas': 'my main' }), t = page(files);
    await t.own.ask();
    await t.press('Load the originals');
    check('fetched', t.requests.length, 2);
    // the next one that the IDE is told to open
    t.kept.delete(FLAG);
    await t.own.ask();
    await t.press('Open');
    t.place();
    check('all of them are as they were', [t.source(), t.told], [{ ...all, 'ide/a.bas': 'mine', 'qb64pe.bas': 'my main' }, []]);
  },

  async 'two presses at once: one box and one load'() {
    const t = page(there({ 'ide/a.bas': 'mine' }));
    await Promise.all([t.own.ask(), t.own.ask()]);
    check('boxes', t.boxes.length, 1);
    const load = t.boxes[0].buttons['Load the originals'], before = t.loaded;
    load();
    load();
    await t.until(() => t.loaded > before);
    await new Promise((done) => setTimeout(done, 20));
    check('requests and loads', [t.requests.length, t.loaded - before], [1, 1]);
  },

  async 'missing files come back, changed ones stay'() {
    const t = page(there({ 'ide/a.bas': 'mine' }));
    t.kept.delete(PLACE + 'ide/b.bi');
    await t.own.ask();
    check('the box', [/Load fetches 1 file, .* and leaves what you have changed/.test(t.boxes[0].text), Object.keys(t.boxes[0].buttons)], [true, ['Load']]);
    await t.press('Load');
    check('the files', [t.source(), t.requests.length], [{ ...all, 'ide/a.bas': 'mine' }, 1]);
  },

  async 'the IDE has ended'() {
    const t = page(there());
    window.qbrtPage.phase = 'ended';
    await t.own.ask();
    check('told', [t.told, t.opens()], [['The IDE has ended. Reload the page to open its source.'], null]);
  },

  'what is built'() {
    page();
    const [main, other] = [PLACE + 'qb64pe.bas', PLACE + 'ide/a.bas'], methods = PLACE + 'ide/ide_methods.bas';
    for (const [what, files, is] of [['the source', [main, methods], true], ['under another name', [PLACE + 'mine.bas', other, methods], true], ['another program in its folder', [PLACE + 'mine.bas', other], false],
      ['a program elsewhere', ['/home/web_user/a.bas', methods], false]])
      check('is it the IDE: ' + what, Own.is(Object.fromEntries(files.map((path) => [path, bytes('')]))), is);
    const word = STANDINS.find((s) => !s.call);
    const given = { [main]: bytes(`x = ${word.word}: a$ = "${word.word}\x93\xff"`), [other]: bytes(`y = ${word.word}\r\n`), [PLACE + 'qb64pe.ico']: bytes(word.word) };
    const before = JSON.stringify(Object.values(given).map(string));
    check('with the stand-ins, byte for byte', Object.values(Own.build(main, given)).map(string),
      [`x = ${word.value}: a$ = "${word.word}\x93\xff"\nSUB web_ide_nothing\nEND SUB\n`, `y = ${word.value}\r\n`, word.word]);
    check('and what was given stays', JSON.stringify(Object.values(given).map(string)), before);
  },

  'the files beside the IDE that was built'() {
    const t = page();
    t.kept.set('/app/settings/config.ini', bytes('changed since'));
    check('they are', Object.fromEntries(Object.entries(t.own.install()).map(([path, data]) => [path, typeof data === 'string' ? data : string(data)])),
      { '/app/internal/temp/root.txt': '/app\n', '/app/settings/config.ini': 'config', '/app/internal/support/x/y.bi': 'y', '/app/internal/c/z.txt': 'z' });
  },

  'the stand-ins'() {
    for (const { word, value, call } of STANDINS) {
      const one = call ? word + '(1, (2), f(3))' : word;
      const { text, uses } = replacer(STANDINS)(`a ${one.toLowerCase()} "${one}" ' ${one}\nb`);
      check(word, [text, uses.reduce((sum, n) => sum + n)], [`a ${value} "${one}" ' ${one}\nb`, 1]);
    }
  },
};
for (name of Object.keys(tests))
  await tests[name]();
console.log(`web-ide-own-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
