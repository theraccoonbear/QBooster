// tools/web-ide/files.mjs (docs/adr/1916-*.md) with stand-ins for the IDE's files, the page and its panel. What needs a
// browser or the IDE itself is in the checks device and phonedevice of scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-files-test.mjs
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
import { Files, clean } from '../tools/web-ide/files.mjs';

const HOME = '/home/web_user', FLAG = '/app/internal/temp/web-ide.open';
let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
}
const bytes = (text) => new TextEncoder().encode(text), string = (data) => new TextDecoder().decode(data);
const size = (text) => bytes(text).length;

// a file of the device
const device = (name, text, more = {}) => ({ name, size: size(text), arrayBuffer: async () => bytes(text).buffer, ...more });

function page(files = {}, { dirs = [HOME], folders = [] } = {}) {
  const kept = new Map(Object.entries(files).map(([path, text]) => [path, bytes(text)])), told = [], placed = [], timers = [];
  globalThis.FS = {
    cwd: () => '/app',
    analyzePath: (path) => ({ exists: kept.has(path) || folders.includes(path) }),
    stat: (path) => ({ mode: kept.has(path) }),
    isFile: (mode) => mode,
    readFile: (path) => kept.get(path).slice(),
    writeFile: (path, data) => kept.set(path, typeof data === 'string' ? bytes(data) : data.slice()),
    rename: (from, to) => {
      if (folders.includes(from))
        folders[folders.indexOf(from)] = to;
      else {
        kept.set(to, kept.get(from));
        kept.delete(from);
      }
    },
  };
  globalThis.Module = { qbrtState: () => ({ storage: dirs && { dirs } }) };
  globalThis.window = { qbrtPage: { phase: 'running' } };
  globalThis.setTimeout = (fn) => timers.push(fn);
  const panel = { busy: false, tell: (text) => told.push(text) };
  const it = new Files(panel, { placed: (path) => placed.push(path) });
  it.start();
  return {
    kept, told, placed, panel, folders, open: (...file) => it.open(device(...file)),
    // the IDE takes the path, and then the file; answer false: Cancel at its question
    ide(answer = true) {
      const path = kept.has(FLAG) ? string(kept.get(FLAG)).replace(/\n$/, '') : null;
      kept.delete(FLAG);
      if (path !== null && answer)
        it.place(path);
      return path;
    },
    later: () => timers.splice(0).forEach((fn) => fn()),
    text: (path) => (kept.has(path) ? string(kept.get(path)) : null),
    paths: () => [...kept.keys()].sort(),
  };
}

const tests = {
  'names'() {
    for (const [given, want] of [['a.bas', 'a.bas'], ['/x/y/a.bas', 'a.bas'], ['C:\\dir\\a.bas', 'a.bas'], ['../../a.bas', 'a.bas'], ['a\n\x00\x7f\u{9b}b.bas', 'ab.bas'],
      ['a\u{202e}sab.bas', 'asab.bas'], ['a\u{2028}b\u{d800}.bas', 'ab.bas'], [' a b.bas ', 'a b.bas'], ['dossi\u{e9}.bas', 'dossi\u{e9}.bas'],
      ['', 'untitled.bas'], ['..', 'untitled.bas'], ['.', 'untitled.bas'], ['x/', 'untitled.bas'], ['.bas', '.bas'], ['noext', 'noext']])
      check(JSON.stringify(given), clean(given), want);
    for (const long of ['x'.repeat(300) + '.bas', '\u{1f600}'.repeat(100) + '.bas', 'x'.repeat(300), 'x.' + 'y'.repeat(400), '.' + 'y'.repeat(400)]) {
      const got = clean(long);
      check(long.slice(0, 5) + ' of ' + size(long) + ' bytes is cut', size(got) <= 255 && size(got) > 190, true);
      check('to whole characters', got.isWellFormed(), true);
    }
    check('the extension stays', clean('x'.repeat(300) + '.bas').slice(-5), 'x.bas');
  },

  async 'the file is put there only when the IDE takes it'() {
    const t = page();
    await t.open('a.bas', 'PRINT 1\r\n');
    check('before', t.paths(), [FLAG]);
    check('the path', t.ide(), HOME + '/a.bas');
    check('the bytes', t.text(HOME + '/a.bas'), 'PRINT 1\r\n');
    check('whether it is stored is looked at', t.placed, [HOME + '/a.bas']);
    t.later();
    check('told', t.told, []);
  },

  async 'nothing is changed with Cancel'() {
    const t = page({ [HOME + '/a.bas']: 'old' });
    await t.open('a.bas', 'new');
    t.ide(false);
    t.later();
    check('the files', [t.paths(), t.text(HOME + '/a.bas'), t.told], [[HOME + '/a.bas'], 'old', []]);
    await t.open('b.bas', 'other');
    t.ide();
    check('and the next file is opened', [t.text(HOME + '/a.bas'), t.text(HOME + '/b.bas')], ['old', 'other']);
  },

  async 'another file of the name stays beside it'() {
    const t = page({ [HOME + '/a.bas']: 'old', [HOME + '/a-copy1.bas']: 'older' });
    await t.open('a.bas', 'new');
    // the answer to the question about unsaved text is a save to that name
    t.kept.set(HOME + '/a.bas', bytes('saved just now'));
    t.ide();
    check('the files', ['a', 'a-copy1', 'a-copy2'].map((n) => t.text(`${HOME}/${n}.bas`)), ['new', 'older', 'saved just now']);
    check('told', t.told, [`There was another ${HOME}/a.bas here. It is kept as ${HOME}/a-copy2.bas.`]);
  },

  async 'the same file again makes no copy'() {
    const t = page({ [HOME + '/a.bas']: 'same' });
    await t.open('a.bas', 'same');
    t.ide();
    check('the files', [t.paths(), t.told], [[HOME + '/a.bas'], []]);
  },

  async 'a folder of the name moves aside, and a long name keeps its length'() {
    const t = page({}, { folders: [HOME + '/a.bas'] });
    await t.open('a.bas', 'new');
    t.ide();
    check('the folder', [t.folders, t.text(HOME + '/a.bas')], [[HOME + '/a-copy1.bas'], 'new']);
    const long = clean('x'.repeat(300) + '.bas'), u = page({ [HOME + '/' + long]: 'old' });
    await u.open(long, 'new');
    u.ide();
    const copy = u.paths().find((p) => p.includes('-copy1')).slice(HOME.length + 1);
    check('the copy of a long name', [size(copy), copy.slice(-11)], [255, 'x-copy1.bas']);
  },

  async 'two files, one after the other'() {
    const t = page();
    await t.open('a.bas', 'one');
    const asked = t.ide(false);
    await t.open('b.bas', 'two');
    check('the paths', [asked, t.ide()], [HOME + '/a.bas', HOME + '/b.bas']);
    check('the second', t.text(HOME + '/b.bas'), 'two');
    await t.open('c.bas', 'first');
    await t.open('c.bas', 'second');
    t.ide();
    check('the last one of a name', t.text(HOME + '/c.bas'), 'second');
  },

  async 'what is refused'() {
    const t = page();
    await t.open('big.bas', 'x', { size: 2000001 });
    await t.open('none.bas', '');
    await t.open('gone.bas', 'x', { arrayBuffer: async () => { throw new Error('not there'); } });
    window.qbrtPage.phase = 'ended';
    await t.open('late.bas', 'x');
    check('told', t.told, ['big.bas is too large: it has 2.0 MB, and this page opens files of up to 2 MB.', 'none.bas is empty.',
      'The browser could not read gone.bas: not there', 'The IDE has ended. Reload the page to open a file.']);
    check('files', t.paths(), []);
    window.qbrtPage.phase = 'running';
    await t.open('most.bas', 'x', { size: 2000000 });
    check('at the limit', t.ide(), HOME + '/most.bas');
  },

  async 'the IDE is in a menu or a window of its own'() {
    const t = page();
    await t.open('a.bas', 'x');
    t.panel.busy = true;
    t.later();
    check('during a build', t.told, []);
    t.panel.busy = false;
    t.later();
    check('told', t.told, ['The IDE opens a.bas when its menu or window is closed.']);
    t.later();
    check('once', t.told.length, 1);
    check('and then it does', t.ide(), HOME + '/a.bas');
  },

  async 'a browser that keeps nothing'() {
    for (const dirs of [[], null]) {
      const t = page({}, { dirs });
      await t.open('a.bas', 'x');
      t.ide();
      check('the file', t.paths(), [HOME + '/a.bas']);
    }
  },
};

for (name of Object.keys(tests))
  try {
    await tests[name]();
  } catch (e) {
    check('no exception', e.stack, '');
  }
console.log(`web-ide-files-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
