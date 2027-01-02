// tools/web-ide/own.mjs and standins.mjs (docs/adr/1929-*.md) and commands.mjs, inside.mjs and own-places.mjs
// (docs/adr/1930-*.md) with made-up files in place of the IDE's source, and stand-ins for the host that has it, for the
// IDE's file system and for the page. What needs a browser or the IDE is in the checks own and lookalike of
// scripts/web-ide-test.mjs.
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
const { PLACES, find, fingerprint } = await import('../tools/web-ide/own-places.mjs');
const KNOWN = PLACES.splice(0);
const { Own } = await import('../tools/web-ide/own.mjs');
const { Inside, MOST, form } = await import('../tools/web-ide/inside.mjs');
const { firstError, inside } = await import('../tools/web-ide/commands.mjs');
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
    for (const what of [/raw\.githubusercontent\.com/, /8 files/, /says nothing about you/, /sees what every site sees: your network address, the name of this site, and which browser you have, with its languages\./, /13 words/, /not quite the unchanged program/, /about half a minute/, /2\.5 GB/, /a phone may not/, /adds what connects an IDE with this page/, /can run programs, but cannot build the IDE once more/, /is gone when you leave it/])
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
    check('with the stand-ins and the procedures, byte for byte', Object.values(Own.build(main, given, 'SUB s\nEND SUB\n').files).map(string),
      [`x = ${word.value}: a$ = "${word.word}\x93\xff"\nSUB s\nEND SUB\n`, `y = ${word.value}\r\n`, word.word]);
    check('and what was given stays', JSON.stringify(Object.values(given).map(string)), before);
  },

  'the files beside the IDE that was built'() {
    const t = page();
    t.kept.set('/app/settings/config.ini', bytes('changed since'));
    check('they are', Object.fromEntries(Object.entries(t.own.install()).map(([path, data]) => [path, typeof data === 'string' ? data : string(data)])),
      { '/app/internal/temp/root.txt': '', '/app/settings/config.ini': 'config', '/app/internal/support/x/y.bi': 'y', '/app/internal/c/z.txt': 'z' });
  },

  'the places of the insertions'() {
    page();
    check('five of source.json', KNOWN.map((p) => [p.file, p.line, /^[0-9a-f]{16}$/.test(p.sum)]), [['utilities/build.bas', 20, true], ['qb64pe.bas', 385, true], ['ide/ide_methods.bas', 1447, true], ['qb64pe.bas', 13529, true], ['qb64pe.bas', 13529, true]]);
    check('the one of them that Run does not need', KNOWN.filter((p) => p.optional).map((p) => p.text), ['IF web_ide_open& THEN GOTO ctrlOpen']);
    const lines = ['IF a THEN', '  b = 1', 'END IF', '', 'c = 2', 'IF d THEN', '  b = 1', 'END IF'];
    const place = (line, count) => ({ file: 'qb64pe.bas', line, lines: count, sum: fingerprint(lines.slice(line - count, line)), text: 'added ' + line });
    check('found', find(lines, place(5, 1)), 5);
    check('there twice', find(lines, place(3, 2)), 0);
    check('told apart by more lines', find(lines, place(3, 3)), 3);
    check('in another layout, and moved', find(["'mine", ...lines.map((l) => l.replaceAll(' ', '   ').toLowerCase() + '\r')], place(5, 1)), 6);
    check('changed', find(lines.map((l) => l.replace('c = 2', 'c = 3')), place(5, 1)), 0);

    const main = PLACE + 'mine.bas', other = PLACE + 'utilities/build.bas', methods = PLACE + 'ide/ide_methods.bas';
    const given = { [main]: bytes(lines.join('\n')), [other]: bytes('one\ntwo\nthree'), [methods]: bytes('m') };
    PLACES.push(place(3, 3), { file: 'utilities/build.bas', line: 1, lines: 1, sum: fingerprint(['one']), text: 'more' }, { ...place(5, 1), text: 'first' }, { ...place(5, 1), text: 'second' });
    const { files, missing, lines: own } = Own.build(main, given, 'PROCEDURES');
    check('the insertions, in their order', Object.values(files).map(string),
      [[...lines.slice(0, 3), 'added 3', ...lines.slice(3, 5), 'first', 'second', ...lines.slice(5), 'PROCEDURES'].join('\n'), 'one\nmore\ntwo\nthree', 'm']);
    check('nothing is missing', missing, '');
    check('the numbers of the own lines', own([3, 4, 5, 6, 7, 8, 9, 11].map((n) => `${main}:${n}: error: ${n}:5: x`).join('\n') + `\n${other}:3: warning: y\n${methods}:3: error: z\nno line`),
      [[3, 3], [4, 3], [5, 4], [6, 5], [7, 5], [8, 5], [9, 6], [11, 8]].map(([n, line]) => `${main}:${line}: error: ${n}:5: x`).join('\n') + `\n${other}:2: warning: y\n${methods}:3: error: z\nno line`);
    check('in their order', Own.build(main, given, '').turned, '');
    const old = given[main];
    given[main] = bytes([...lines.slice(3), ...lines.slice(0, 3)].join('\n'));
    PLACES[0] = { ...PLACES[0], sum: fingerprint(['IF a THEN', '  b = 1', 'END IF']) };
    const turned = Own.build(main, given, '');
    check('two that have changed their order', [turned.missing, turned.turned], ['', 'The IDE is not built: in qb64pe.bas, the code around line 3 of the original now comes after that around line 5. What the page adds there, for Run in the IDE inside, needs the two in their old order.']);
    given[main] = old;
    PLACES.splice(2, 0, { file: 'ide/ide_methods.bas', line: 1, lines: 1, sum: fingerprint(['m']), text: 'grid', optional: true });
    const all = Own.build(main, given, 'PROCEDURES');
    check('the optional one', [Object.values(all.files).map(string)[2], all.missing], ['m\ngrid', '']);
    given[methods] = bytes('M2\nm3');
    const fewer = Own.build(main, given, 'PROCEDURES');
    check('the place of the optional one is gone: the others, and no word of it', [Object.values(fewer.files).map(string), fewer.missing, fewer.turned, fewer.lines(`${main}:5: error: x\n${other}:3: error: y\n${methods}:2: error: z`)],
      [[...Object.values(all.files).map(string).slice(0, 2), 'M2\nm3'], '', '', `${main}:4: error: x\n${other}:2: error: y\n${methods}:2: error: z`]);
    given[methods] = bytes('m');
    PLACES.splice(2, 1);
    given[other] = bytes('uno\ntwo');
    const without = Own.build(main, given, 'PROCEDURES');
    check('one place that is gone: none of them, and why', [Object.values(without.files).map(string), /goes after line 1 of the original utilities\/build\.bas/.test(without.missing), without.lines(main + ':9: error: x')],
      [[lines.join('\n') + '\nSUB web_ide_nothing\nEND SUB\n', 'uno\ntwo', 'm'], true, main + ':9: error: x']);
    PLACES.length = 0;
  },

  'what a frame may ask for'() {
    const data = bytes('x'), good = { build: '/app/a.bas', files: { '/app/b.bi': data, '/app/a.bas': data } };
    check('a build, the program first', Object.keys(form(good).files), ['/app/a.bas', '/app/b.bi']);
    check('copies', form(good).files['/app/a.bas'] === data, false);
    check('no text', form({ build: '', files: {} }), { build: '', files: {} });
    check('a start', form({ start: 3, args: ['a'], more: 1 }), { start: 3, args: ['a'] });
    const build = (path) => ({ build: path, files: { [path]: data } });
    for (const bad of [undefined, null, 'x', {}, { build: 1, files: {} }, { build: '/a' }, { build: '/a', files: null }, { build: '/a', files: { '/b': data } }, { build: '/a', files: { '/a': 'x' } }, { build: '', files: { '/a': data } },
      build('a.bas'), build('/'), build('/a/'), build('//a'), build('/a//b'), build('/a/../b'), build('/./a'), build('/a/..'), build('/a\0b'), build('__proto__'),
      { start: '1', args: [] }, { start: 1.5, args: [] }, { start: 1 }, { start: 1, args: 'a' }, { start: 1, args: [1] }])
      check('refused: ' + JSON.stringify(bad)?.slice(0, 60), form(bad), null);
    check('names like those', [build('/app/..a'), build('/outer/a')].map((r) => 'files' in form(r)), [true, true]);
    check('where the tools have files, and a long name', [build('/out/a'), build('/out'), build('/kit/x/a'), build('/' + 'a'.repeat(MOST.path))].map((r) => /Save it in another folder/.test(form(r).why)), [true, true, true, true]);
    check('arguments', [Array(MOST.args).fill(''), Array(MOST.args + 1).fill(''), ['a'.repeat(MOST.text)], ['a'.repeat(MOST.text + 1)]].map((args) => /at most 100 arguments, each of at most 10000 characters/.test(form({ start: 1, args }).why)), [false, true, false, true]);
    const many = (n) => ({ build: '/0', files: Object.fromEntries(Array.from({ length: n }, (_, i) => ['/' + i, data])) });
    check('files', [many(MOST.files), many(MOST.files + 1)].map((r) => /too large/.test(form(r).why)), [false, true]);
    check('bytes', [{}, { '/b': data }].map((more) => /too large/.test(form({ build: '/a', files: { '/a': new Uint8Array(MOST.bytes), ...more } }).why)), [false, true]);
  },

  async 'a build and a start for the frame'() {
    let active = true, pressed = true, build, runs = [], bar = [];
    const press = () => { pressed = true; };
    Object.defineProperty(globalThis, 'navigator', { configurable: true, value: { userActivation: { get isActive() { return active; } } } });
    const builder = { build: (main, files, options) => new Promise((done, failed) => { build = { main, files, options, done, failed }; }), cancel() {} };
    const panel = { pressed() { const was = pressed; pressed = false; return was; }, say: (text) => bar.push(text), buildingInside: () => (text) => bar.push('done ' + text), runInside: async (program) => { runs.push(program); return 3; } };
    const make = (missing = '') => new Inside(builder, panel, { missing, own: Own.nested }), answers = [], ask = (i, request) => i.ask(request, (a) => answers.push(a));
    const good = { build: '/app/a.bas', files: { '/app/a.bas': bytes('x') } }, i = make();
    let first = ask(i, good);
    await ask(i, good);
    check('one at a time', [answers.length, build.options], [0, { keep: false }]);
    build.done({ wasm: bytes('w'), glue: bytes('g') });
    await first;
    check('built', answers.splice(0), [{ status: 0, text: 'Built.\n', program: 1, error: null, again: false }]);
    active = false;
    press();
    await ask(i, { start: 1, args: ['a'] });
    check('its first start needs no other key', [answers.splice(0), runs.length, runs[0].args, 'shell' in runs[0]], [[{ status: 3 }], 1, ['a'], false]);
    bar.length = 0;
    await ask(i, { start: 1, args: [] });
    press();
    await ask(i, good);
    check('without a key', [answers.splice(0).map((a) => [a.status, a.again]), runs.length, bar.map((b) => /Press F5 once more/.test(b))], [[[2, null], [2, true]].map(([s, a]) => [s, a ?? undefined]), 1, [true, true]]);
    active = true;
    bar.length = 0;
    await ask(i, { start: 1, args: [] });
    await ask(i, good);
    check('the browser counts one that was on the page', [answers.splice(0).map((a) => a.status), runs.length, bar.length], [[2, 2], 1, 2]);
    press();
    await ask(i, { start: 1, args: [] });
    await ask(i, { start: 1, args: [] });
    await ask(i, good);
    check('one key, one start and no build', [answers.splice(0).map((a) => a.status), runs.length], [[3, 2, 2], 2]);
    press();
    first = ask(i, good);
    build.done({ wasm: bytes('w'), glue: bytes('g') });
    await first;
    await ask(i, good);
    check('one key, one build', answers.splice(0).map((a) => a.status), [0, 2]);
    press();
    first = ask(i, good);
    build.failed(Object.assign(new Error('Stopped.'), { kind: 'stopped' }));
    await first;
    await ask(i, { start: 2, args: [] });
    check('what was built and not started does not start by itself after Stop in the next build', [answers.splice(0).map((a) => a.status), runs.length], [[2, 2], 2]);
    bar.length = 0;
    await ask(i, { start: 2, args: Array(MOST.args + 1).fill('') });
    check('too many arguments get an answer', [answers.splice(0), bar.length], [[{ status: 2 }], 1]);
    await ask(i, { start: 3, args: [] });
    check('a program that is not there', [answers.splice(0), runs.length], [[{ status: -1 }], 2]);
    for (const [kind, error, again, shown] of [['program', { line: 7, what: 'no' }, false, ''], ['c', null, false, 'why'], ['memory', null, true, 'why'], ['stopped', null, true, '']]) {
      bar.length = 0;
      press();
      first = ask(i, good);
      build.failed(Object.assign(new Error('why'), { kind, text: '/app/a.bas:7: error: no' }));
      await first;
      check('failed: ' + kind, [answers.splice(0).map((a) => [a.status, a.error, a.again]), bar], [[[2, error, again]], ['done ' + shown]]);
    }
    for (const [what, it, request, said] of [['no place', make('Why not.'), good, /^Why not\.$/], ['no text', make(), { build: '', files: {} }, /did not hand over/], ['the IDE again', make(), { build: '/x/A.bas', files: { '/x/A.bas': bytes(''), '/x/IDE/ide_methods.bas': bytes('') } }, /^An IDE inside the IDE inside is not built\./],
      ['too large', make(), { build: '/a', files: { '/a': new Uint8Array(MOST.bytes + 1) } }, /at most 64 files and 4 MB/]]) {
      build = null;
      bar.length = 0;
      await ask(it, request);
      check(what, [build, answers.splice(0).map((a) => [a.status, a.again]), bar.length, said.test(bar[0])], [null, [[2, false]], 1, true]);
    }
  },

  async 'the commands in the frame'() {
    const t = page({ '/app/internal/temp/web-ide.txt': 'mark\n/app/\n\n', '/app/internal/temp/web-ide.bas': "'$INCLUDE:'x.bi'\n", '/app/x.bi': 'x', '/app/log.txt': '' });
    const asked = [];
    let answer = { status: 0, text: 'log\n', program: 5, error: null, again: false };
    const shell = inside(async (request) => { asked.push(request); return answer; });
    const get = (path) => (t.kept.has(path) ? string(t.kept.get(path)) : null), MAKE = "make OS=lnx EXE='./un titled' >> internal/temp/log.txt";
    check('others', [shell('chmod +x a'), shell('command -v xterm'), shell('command -v x'), shell('rm a'), shell('find a | sort'), shell('./x')], [0, 0, 1, -1, -1, -1]);
    check('none of them to the page', asked, []);
    check('pwd', [shell('pwd > /app/internal/temp/root.txt'), get('/app/internal/temp/root.txt')], [0, '/app\n']);
    check('make', [await shell(MAKE), asked.length, asked[0].build, Object.keys(asked[0].files)], [0, 1, '/app/untitled.bas', ['/app/untitled.bas', '/app/x.bi']]);
    check('the program is there', /^Built by QBooster/.test(get('/app/un titled')), true);
    answer = { status: 7 };
    check('it starts', [await shell("'/app/un titled' a 'b c'"), asked[1]], [7, { start: 5, args: ['a', 'b c'] }]);
    check('at once when the IDE does not wait', [shell("xterm -e '/app/un titled'", true), asked[2]], [0, { start: 5, args: [] }]);
    answer = { status: 2, text: '', error: { line: 4, what: 'no' }, again: true };
    check('an error', [await shell(MAKE), get('/app/internal/temp/web-ide.err'), get('/app/internal/temp/web-ide.again')], [2, '4\nno\n', '']);
    t.kept.delete('/app/internal/temp/web-ide.bas');
    answer = { status: 2 };
    check('no text', [await shell(MAKE), asked.at(-1)], [2, { build: '', files: {} }]);
    check('the error of an included file', firstError('/a/x.bi:3: error: no', '/a/m.bas', bytes("1\n'$include:'x.bi'")), { line: 2, what: 'no (line 3 of the included file x.bi)' });
  },

  // the IDE inside gets a size again until its grid is that size, when it waits for a key, and at most six times
  'the size of the IDE'() {
    const t = page(), flag = '/app/internal/temp/web-ide.grid', { setTimeout, clearTimeout } = globalThis, state = { told: [1160, 790], w: 960, h: 640 };
    let timers = [], again = 0;
    globalThis.Module = { qbrtState: () => state, qbrtResizeAgain: () => again++ };
    globalThis.setTimeout = (fn, ms) => timers.push([fn, ms]);
    globalThis.clearTimeout = (id) => { if (id) timers[id - 1] = null; };
    const shell = inside(async () => ({}));
    // the pauses that end, and whether the IDE is then asked for a sign
    const pass = () => { const due = timers.filter(Boolean); timers = []; t.kept.delete(flag); due.forEach(([fn]) => fn()); return [due.map(([, ms]) => ms), t.kept.has(flag)]; };
    const sign = () => { t.kept.delete(flag); return shell('web-ide-grid'); };
    shell.resized();
    check('not before it runs', pass(), [[250], false]);
    shell('pwd >/app/internal/temp/root.txt');
    check('when it runs', pass(), [[250], true]);
    check('a grid of the size before', [sign(), again], [0, 1]);
    check('a longer pause', pass(), [[500], true]);
    Object.assign(state, { w: 1160, h: 784 });
    check('the grid has followed', [sign(), again, pass()], [0, 1, [[], false]]);
    Object.assign(state, { told: [1300, 900], w: 1300, h: 800 });
    shell.resized();
    const pauses = [];
    for (let n = 0; n < 20; n++) {
      pauses.push(...pass()[0]);
      sign();
    }
    check('one that never follows, or only in part', [again, pauses], [7, [250, 500, 1000, 2000, 4000, 8000]]);
    shell.resized();
    shell.resized();
    check('another size of the page begins the count again', [pass(), sign(), again], [[[250], true], 0, 8]);
    Object.assign(globalThis, { setTimeout, clearTimeout });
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
