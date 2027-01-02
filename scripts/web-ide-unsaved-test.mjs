// tools/web-ide/unsaved.mjs (docs/adr/1762-*.md) with stand-ins for the browser, the IDE's files and the page's
// panel: single cases, then the ADR's rules after each step of random orders of events, the same in each run. What
// needs a browser or the IDE itself is in scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-unsaved-test.mjs [SEED]
//   SEED  only this one of the random orders, with its steps
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
import { readFileSync } from 'node:fs';
import { Store, Tab as FilesTab } from './browser-files-world.mjs';

const HOME = '/home/web_user';
const PLACE = 'qbooster:/apps/ide/:unsaved';
// Each page has the module with globals of its own, so that two can be open
const GLOBALS = ['FS', 'Module', 'navigator', 'document', 'window', 'indexedDB', 'sessionStorage', 'location', 'URL', 'Blob', 'crypto', 'setTimeout', 'clearTimeout', 'console', 'Date'];
const load = new Function(...GLOBALS, readFileSync(new URL('../tools/web-ide/unsaved.mjs', import.meta.url), 'utf8').replace('export class', 'class') + '\nreturn Unsaved;');

let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  const ok = want instanceof RegExp ? want.test(got) : JSON.stringify(got) === JSON.stringify(want);
  if (!ok) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${want instanceof RegExp ? want : JSON.stringify(want)}`);
  }
}

const bytes = (text) => new TextEncoder().encode(text), string = (data) => new TextDecoder().decode(data);
// everything that is ready to run has run
const turn = () => new Promise((next) => setImmediate(next));

// An entry of undo.bin: lines of text, and what else it says, by place
function entry(text, other = {}) {
  const lines = text.split('\n').slice(0, -1), marks = other.marks ?? [], numbers = [1, 1, 1, 1, 0, 0, 0, lines.length, 1, 1, marks.length / 2, ...marks];
  for (const [at, n] of Object.entries(other))
    if (at !== 'marks')
      numbers[at] = n;
  const body = lines.reduce((sum, l) => sum + l.length + 8, 0), data = new Uint8Array(4 * numbers.length + 12 + body), view = new DataView(data.buffer);
  let at = 0;
  const put = (n) => { view.setInt32(at, n, true); at += 4; };
  put(data.length - 8);
  numbers.forEach(put);
  put(body);
  for (const line of lines) {
    put(line.length);
    data.set(bytes(line), at);
    at += line.length;
    put(line.length);
  }
  put(data.length - 8);
  return data;
}

// A request of the database, whose result cannot be read before it is there
class Asked {
  readyState = 'pending';
  #result;
  get result() {
    if (this.readyState === 'pending')
      throw new Error('the request has not finished');
    return this.#result;
  }
  give(result) {
    this.#result = result;
    this.readyState = 'done';
    this.onsuccess?.();
  }
  fail(error) {
    this.error = error;
    this.readyState = 'done';
    this.onerror?.();
  }
}

// The browser of one person: its database, its locks, its time, and what of it fails
class World {
  records = new Map();
  locks = new Map();         // the page that has each
  jobs = [];                 // of the database, in their order
  now = 1e6;
  still = false;             // whether the clock stands still while something is done
  timers = [];
  refuse = () => null;       // (what, id): the error of a request, or null
  stuck = () => false;       // (what): whether the database is at this request for ever
  before = () => {};         // (what, id), before each request
  changed = () => {};        // (page, records before, records after), before a transaction is done
  // whether the result comes after the end of a transaction that was committed, as a large one in Chrome; or an error in
  // its place
  late = () => false;
  pause = 0;                 // the database does nothing before this time
  first = new Map();         // how often the page that first had each lock had been left by then
  begun = 0;
  writer = 0;                // how often the page of the present transaction had been left when it began
  ids = 0;

  get ready() {
    return this.jobs.length > 0 && this.now >= this.pause;
  }

  // the next job of the database, and what follows from it
  async step() {
    await this.jobs.shift()?.();
    await turn();
  }

  async advance(ms) {
    for (const end = this.now + ms; ;) {
      const next = this.timers.filter((t) => t.tab.state === 'open' && t.at <= end).sort((a, b) => a.at - b.at)[0];
      if (!next) {
        this.now = end;
        return;
      }
      this.timers.splice(this.timers.indexOf(next), 1);
      this.now = Math.max(this.now, next.at);
      next.fn();
      await turn();
    }
  }

  // until the promise is done, or nothing can happen any more
  async during(promise) {
    let done = false;
    promise.finally(() => { done = true; }).catch(() => {});
    await turn();
    for (let i = 0; !done && i < 2000; i++)
      await (this.ready ? this.step() : this.advance(10));
    if (!done)
      throw new Error('nothing happens any more');
    return promise;
  }

  transaction(tab) {
    const world = this, asked = [], all = {}, { visits } = tab, ask = (what, value) => { const r = new Asked(); asked.push([what, value, r]); return r; };
    let committed = false;
    world.begun++;
    all.objectStore = () => Object.fromEntries(['put', 'delete', 'get', 'getAll'].map((what) => [what, (value) => ask(what, value)]));
    all.commit = () => {
      committed = true;
      tab.writes += asked.some(([what]) => what === 'put');
    };
    world.jobs.push(async () => {
      const after = new Map(world.records), slow = committed && world.late(), late = slow ? [] : null;
      for (let i = 0; i < asked.length; i++) {
        const [what, value, request] = asked[i];
        world.before(what, value?.id ?? value);
        if (world.stuck(what))
          return;
        all.error = world.refuse(what, value?.id ?? value);
        if (all.error)
          return tab.soon(() => all.onabort());
        let result;
        if (what === 'put')
          after.set(value.id, structuredClone(value));
        else if (what === 'delete')
          after.delete(value);
        else
          result = structuredClone(what === 'get' ? after.get(value) : [...after.values()]);
        // a page that is gone asks for no more, and then nothing of the transaction is done
        if (!committed && tab.state !== 'open')
          return tab.soon(() => { all.error = new Error('the page was left'); all.onabort(); });
        if (late)
          late.push(() => (slow === true ? request.give(result) : request.fail(slow)));
        else
          request.give(result);
      }
      const before = world.records;
      world.records = after;
      world.writer = visits;
      world.changed(tab, before, after);
      tab.soon(() => all.oncomplete());
      late?.forEach((give) => tab.soon(give));
    });
    return all;
  }

  // locks: true, null (none in this browser) or 'refused'
  manager(tab, locks) {
    const world = this;
    return locks && {
      request(id, options, fn) {
        if (locks === 'refused')
          return Promise.reject(new Error('refused'));
        if (world.locks.has(id))
          return Promise.resolve(fn(null));
        world.locks.set(id, tab);
        if (!world.first.has(id))
          world.first.set(id, tab.visits);
        return Promise.resolve(fn({})).finally(() => world.locks.get(id) === tab && world.locks.delete(id));
      },
    };
  }

  texts() {
    return [...this.records.values()].map((r) => string(r.text)).sort();
  }
}

// A tab of the IDE's page, from its start. files: what the browser stored of the IDE's files
class Tab {
  told = [];
  offers = [];
  waiting = [];
  visits = 0;
  writes = 0;                // its transactions that store a text, begun
  state = 'open';            // or 'left', kept by the browser for Back, or 'gone'

  saved = new Map();
  refused = new Set();
  byHand = new Set();

  constructor(world, { session = new Map(), files = {}, locks = true, storage } = {}) {
    Object.assign(this, { world, session, storage: { state: 'persistent', dirs: [HOME], error: '', busy: false, ...storage } });
    const tab = this, kept = new Map(Object.entries(files).map(([path, text]) => [path, bytes(text)]));
    const dirs = ['/', '/app', '/app/settings', '/app/internal', '/app/internal/temp', '/dev', '/tmp', HOME, HOME + '/sub'];
    tab.files = kept;
    tab.document = Object.assign(new EventTarget(), { visibilityState: 'visible', createElement: () => ({ click() { tab.got = this.download + ': ' + tab.got; } }) });
    tab.window = new EventTarget();
    const Unsaved = load({
      cwd: () => '/app',
      analyzePath: (path) => ({ exists: kept.has(path) || dirs.includes(path) }),
      stat: (path) => ({ mode: kept.has(path) ? 'file' : 'dir' }),
      isDir: (mode) => mode === 'dir',
      isFile: (mode) => mode === 'file',
      readFile: (path) => kept.get(path).slice(),
      writeFile: (path, data) => kept.set(path, typeof data === 'string' ? bytes(data) : data.slice()),
      open: (path) => kept.get(path),
      read: (file, data, offset, length, position) => data.set(file.subarray(position, position + length), offset),
      close() {},
    }, { qbrtState: () => ({ storage: tab.storage }) }, { locks: world.manager(tab, locks) }, tab.document, tab.window, {
      open(at) {
        check('the database', at, PLACE);
        const request = {};
        world.jobs.push(() => {
          if (world.stuck('open'))
            return;
          const error = world.refuse('open');
          Object.assign(request, { error, result: { createObjectStore() {}, transaction: () => world.transaction(tab) } });
          tab.soon(() => (error ? request.onerror : request.onsuccess)());
        });
        return request;
      },
    }, session instanceof Map ? { getItem: (k) => session.get(k) ?? null, setItem: (k, v) => session.set(k, v) } : session,
    { href: 'http://localhost/apps/ide/index.html' },
    class extends URL { static createObjectURL = (blob) => { tab.got = blob.text; return 'blob:'; }; static revokeObjectURL() {} },
    class { constructor([data]) { this.text = string(data); } },
    // no randomUUID, as in a page without HTTPS
    { getRandomValues: (data) => data.fill(0).map((byte, i) => (i < 4 ? ++world.ids >> 8 * i : tab.world.ids) & 255) },
    (fn, ms) => { const timer = { tab, at: world.now + ms, fn }; world.timers.push(timer); return timer; },
    (timer) => { const i = world.timers.indexOf(timer); if (i >= 0) world.timers.splice(i, 1); }, { error() {} },
    // the world's time, so that every run has the same order; no two texts have the same
    { now: () => (world.still ? world.now : ++world.now) });
    tab.unsaved = new Unsaved({
      tell: (text) => tab.told.push(text),
      offer: (text, buttons, closed) => {
        const box = { text, buttons, open: true, close: () => { if (box.open) { box.open = false; closed(); } } };
        tab.offers.push(box);
        return box.close;
      },
    });
  }

  // the text of a box, as its button Download gives it
  text(box) {
    box.buttons.Download();
    return this.got.slice(this.got.indexOf(': ') + 2);
  }

  // what the browser tells the page: at once, when the page is shown again, or never
  soon(fn) {
    if (this.state === 'open')
      fn();
    else if (this.state === 'left')
      this.waiting.push(fn);
  }

  async start() {
    await this.world.during(this.unsaved.start());
    return this;
  }

  // the text that the IDE asks about, or null
  asks() {
    return this.files.has('/app/settings/autosave.bin') ? this.files.get('/app/settings/undo.bin').slice(12) : null;
  }

  types(text, path = HOME, file = '') {
    this.files.set('/app/settings/undo.bin', new Uint8Array([...new Uint8Array(12), ...entry(text)]));
    this.unsaved.keep(13, path, file);
  }

  saves(text, path) {
    this.files.set(path, bytes(text));
    this.unsaved.written(path);
  }

  hide() {
    this.document.visibilityState = 'hidden';
    this.document.dispatchEvent(new Event('visibilitychange'));
    this.document.visibilityState = 'visible';
  }

  // to another page, by a link: the browser keeps this one for Back
  async leave() {
    this.window.dispatchEvent(new Event('pagehide'));
    this.state = 'left';
    this.visits++;
    await turn();
  }

  async comesBack() {
    this.state = 'open';
    // each event of the browser is over before the next
    for (const fn of this.waiting.splice(0)) {
      fn();
      await turn();
    }
    this.window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted: true }));
    await turn();
  }

  async ends() {
    this.state = 'gone';
    for (const [id, tab] of this.world.locks)
      if (tab === this)
        this.world.locks.delete(id);
    await turn();
  }

  async stored() {
    await turn();
    for (let i = 0; i < 2000 && !(this.unsaved.idle && !this.world.jobs.length); i++)
      await (this.world.ready ? this.world.step() : this.world.advance(50));
    check('the page has stored everything', this.unsaved.idle, true);
  }

  // stored at once, as when the page is hidden
  async put(text, path, file) {
    this.types(text, path, file);
    this.hide();
    await this.stored();
  }

  async yes() {
    await this.world.during(this.unsaved.recover('/app/internal/temp/web-ide.back'));
    return string(this.files.get('/app/internal/temp/web-ide.back'));
  }
}

// a world with this text left behind in it; change: of its record
async function left(text, change = {}, path = HOME, file = 'x.bas') {
  const world = new World(), tab = await new Tab(world).start();
  await tab.put(text, path, file);
  await tab.ends();
  for (const r of world.records.values())
    Object.assign(r, change);
  return world;
}

const refused = (what) => (asked) => (asked === what ? new Error('no room') : null);
const tests = {
  async 'a text that is left is offered with its folder and name'() {
    const world = await left('PRINT 1\n', {}, HOME + '/sub'), tab = await new Tab(world).start();
    check('the entry', [...tab.asks()], [...entry('PRINT 1\n')]);
    check('folder and name', await tab.yes(), HOME + '/sub\nx.bas\n');
    check('told', tab.told, []);
    check('the record stays until the text is stored again', world.texts(), ['PRINT 1\n']);
    await tab.put('PRINT 2\n');
    check('and then has it', world.texts(), ['PRINT 2\n']);
  },

  async 'Download gives the program on the screen, saved or not'() {
    const tab = await new Tab(new World()).start(), file = HOME + '/x.bas';
    const got = () => { tab.got = ''; tab.unsaved.download(); return [tab.unsaved.name, tab.got]; };
    check('the name at the start', tab.unsaved.name, '');
    tab.types('PRINT 1\n');
    check('without a name', got(), ['untitled.bas', 'untitled.bas: PRINT 1\n']);
    tab.saves('Print 1\n', file);
    check('after a save, the file', got(), ['x.bas', 'x.bas: Print 1\n']);
    tab.types('PRINT 2\n', HOME, 'x.bas');
    check('what is not saved', got(), ['x.bas', 'x.bas: PRINT 2\n']);
    tab.files.set(HOME + '/y.bas', bytes('PRINT 3\r\n'));
    tab.unsaved.none(HOME + '/y.bas');
    check('a file that was opened, as it is', got(), ['y.bas', 'y.bas: PRINT 3\r\n']);
    tab.files.delete(HOME + '/y.bas');
    check('and when it is gone', [got()[1], tab.told], ['', ['The page does not have the text of y.bas any more.']]);
    tab.unsaved.none('');
    check('after New', tab.unsaved.name, '');
  },

  async 'a saved version whose file the page gives another name'() {
    const file = HOME + '/x.bas', copy = HOME + '/x-copy1.bas';
    for (const stored of [true, false]) {
      const world = new World(), tab = await new Tab(world).start();
      tab.types('PRINT 1\n', HOME, 'x.bas');
      tab.storage.busy = true;
      tab.saves('PRINT 1\n', file);
      await turn();
      while (world.jobs.length)
        await world.step();
      const [old] = world.records.keys();
      // as Files.place() does it, and then the IDE has loaded the file
      tab.files.set(copy, tab.files.get(file));
      tab.unsaved.moved(file, copy);
      tab.files.set(file, bytes('PRINT 2\n'));
      tab.unsaved.placed(file);
      tab.unsaved.download();
      check('until the IDE has loaded it, Download gives the saved version', tab.got, 'x-copy1.bas: PRINT 1\n');
      tab.unsaved.none(file);
      if (stored) {
        tab.storage.busy = false;
        await tab.stored();
        check('no record is left', world.texts(), []);
        check('told', tab.told, []);
      } else {
        tab.hide();
        await turn();
        while (world.jobs.length)
          await world.step();
        check('the record until then', [...world.records.values()].map((r) => [r.path, r.name, string(r.text)]), [[HOME, 'x-copy1.bas', 'PRINT 1\n']]);
        check('it is a new one', [old !== undefined, world.records.has(old)], [true, false]);
      }
    }
  },

  async 'a file of the page itself that the browser does not store'() {
    const tab = await new Tab(new World(), { storage: { error: 'no room' } }).start();
    tab.files.set(HOME + '/x.bas', bytes('PRINT 1\n'));
    tab.unsaved.placed(HOME + '/x.bas');
    await tab.stored();
    check('told', tab.told.join(), /^The file \/home\/web_user\/x\.bas is lost when this page goes\.\nno room$/);
  },

  async 'the newest of the texts that are left comes first'() {
    for (const last of ['a', 'b']) {
      const world = new World(), a = await new Tab(world).start(), b = await new Tab(world).start();
      await a.put('of a\n');
      await b.put('of b\n');
      if (last === 'a')
        await a.put('of a\n');
      await a.ends();
      await b.ends();
      const tab = await new Tab(world).start();
      check(`the last was ${last}`, [...tab.asks()], [...entry(`of ${last}\n`)]);
    }
  },
  async 'what is typed after a save is newer, also when the clock stands still'() {
    const world = new World(), tab = await new Tab(world, { storage: { error: 'no room' } }).start();
    world.still = true;
    tab.types('PRINT 1\n');
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    tab.types('PRINT 2\n', HOME, 'x.bas');
    tab.hide();
    await tab.stored();
    check('the records', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    await tab.ends();
    check('the first that is offered', [...(await new Tab(world).start()).asks()], [...entry('PRINT 2\n')]);
  },

  // The editor is empty
  async 'the last text stays when all of it is cut, until there is another'() {
    for (const cut of [(tab) => tab.unsaved.none(), (tab) => tab.types('\n \t\n')]) {
      const world = new World(), tab = await new Tab(world).start();
      await tab.put('PRINT 1\n', HOME + '/sub', 'x.bas');
      // not in its record yet
      tab.types('PRINT 2\n', HOME + '/sub', 'x.bas');
      cut(tab);
      check('there is nothing to download', tab.unsaved.name, '');
      cut(tab);
      await tab.stored();
      check('the record', world.texts(), ['PRINT 2\n']);
      // the page is lost
      const again = new World();
      again.records = structuredClone(world.records);
      const next = await new Tab(again).start();
      check('it is offered', [...next.asks() ?? []], [...entry('PRINT 2\n')]);
      check('folder and name', await next.yes(), HOME + '/sub\nx.bas\n');
      // or it goes on
      tab.unsaved.none('');
      await tab.stored();
      check('after New and No', world.texts(), ['PRINT 2\n']);
      tab.files.set(HOME + '/y.bas', bytes(''));
      tab.unsaved.written(HOME + '/y.bas');
      await tab.stored();
      check('after a save without text', world.texts(), ['PRINT 2\n']);
      world.refuse = refused('put');
      await tab.put('PRINT 3\n');
      check('when the next text is not stored', world.texts(), ['PRINT 2\n']);
      world.refuse = () => null;
      tab.hide();
      await tab.stored();
      check('and when it is', world.texts(), ['PRINT 3\n']);
      tab.saves('PRINT 3\n', HOME + '/x.bas');
      await tab.stored();
      check('and is saved', world.texts(), []);
    }
  },
  async 'the last text is on its way as soon as it is cut'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.unsaved.none();
    await tab.ends();
    while (world.jobs.length)
      await world.step();
    check('the record of a page that is gone at once', world.texts(), ['PRINT 1\n']);
  },
  async 'the name of a text that was cut, when its file is moved or is another program\'s'() {
    const x = HOME + '/x.bas', copy = HOME + '/x-copy1.bas';
    // as Files.place() does it
    const moved = (tab) => {
      tab.files.set(copy, tab.files.get(x));
      tab.unsaved.moved(x, copy);
      tab.files.set(x, bytes('PRINT 9\n'));
      tab.unsaved.placed(x);
    };
    const placed = (tab) => {
      tab.files.set(x, bytes('PRINT 9\n'));
      tab.unsaved.placed(x);
    };
    for (const [what, change, want] of [['a file of the device opened, and the one here kept as a copy', moved, HOME + '\nx-copy1.bas\n'], ['a file of the device where there was none', placed, HOME + '\n\n'],
      ['another program saved there', (tab) => tab.saves('PRINT 9\n', x), HOME + '\n\n'], ['the empty text saved there', (tab) => tab.saves('\n', x), HOME + '\nx.bas\n'],
      ['another file', (tab) => tab.saves('PRINT 9\n', HOME + '/y.bas'), HOME + '\nx.bas\n']]) {
      const world = new World(), tab = await new Tab(world, { files: change === placed ? {} : { [x]: 'PRINT 0\n' } }).start();
      await tab.put('PRINT 1\n', HOME, 'x.bas');
      tab.unsaved.none();
      await tab.stored();
      // at once, before the browser has stored the files: the page can crash until then
      tab.storage.busy = true;
      change(tab);
      await tab.ends();
      while (world.jobs.length)
        await world.step();
      const next = await new Tab(world, { files: Object.fromEntries([...tab.files].filter(([path]) => path.startsWith(HOME)).map(([path, data]) => [path, string(data)])) }).start();
      check(what + ': the text', [...next.asks() ?? []], [...entry('PRINT 1\n')]);
      check(what + ': folder and name', await next.yes(), want);
    }
  },
  async 'a text that is cut after its recovery'() {
    const world = await left('PRINT 1\n', { tries: 1 }), tab = await new Tab(world).start();
    await tab.yes();
    tab.unsaved.none();
    await tab.stored();
    check('the record, and its tries', [...world.records.values()].map((r) => [string(r.text), r.tries]), [['PRINT 1\n', 0]]);
    await tab.leave();
    const next = await new Tab(world).start();
    check('it is offered to another page', !!next.asks(), true);
    await tab.comesBack();
    await tab.stored();
    check('and stays when the first is shown again', world.texts(), ['PRINT 1\n']);
  },
  async 'a text that is cut keeps the saved version that belongs to it'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.saves('PRINT 1\n', '/tmp/x.bas');
    tab.types('PRINT 2\n', '/tmp', 'x.bas');
    tab.unsaved.none();
    await tab.stored();
    check('the records', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    const [saved, last] = ['PRINT 1\n', 'PRINT 2\n'].map((text) => [...world.records.values()].find((r) => string(r.text) === text));
    check('the last text names the saved version', last.after, saved.id);
    await tab.ends();
    check('which comes first', [...(await new Tab(world, { session: tab.session }).start()).asks()], [...entry('PRINT 2\n')]);
  },

  // Save
  async 'the record stays until the browser has the file'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.storage.busy = true;
    tab.saves('Print 1\n', HOME + '/x.bas');
    await world.step();
    await world.advance(500);
    check('while the file is stored', world.texts(), ['Print 1\n']);
    // the tab goes now: the file was not stored
    const again = new World();
    again.records = structuredClone(world.records);
    const without = await new Tab(again).start();
    check('without the file', !!without.asks(), true);
    await without.ends();
    // or it was
    const next = await new Tab(again, { files: { [HOME + '/x.bas']: 'Print 1\n' } }).start();
    check('with the file', next.asks(), null);
    await next.stored();
    check('its record', again.texts(), []);
    tab.storage.busy = false;
    await tab.stored();
    check('when the file is stored', world.texts(), []);
    check('told', tab.told, []);
  },
  async 'a file that the browser refuses'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.storage.busy = true;
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    Object.assign(tab.storage, { busy: false, error: 'the files are not stored: no room' });
    await tab.stored();
    check('told', tab.told.join(), /x\.bas is lost when this page goes[^]*offers it at the next visit[^]*no room/);
    tab.unsaved.none('');
    await tab.stored();
    check('the record', world.texts(), ['PRINT 1\n']);
    // the next save of any file stores this one too
    tab.storage.error = '';
    tab.saves('PRINT 0\n', HOME + '/y.bas');
    await tab.stored();
    check('the record when the browser has the file', world.texts(), []);
  },
  async 'a saved version that the browser does not keep gives way only to a newer one'() {
    for (const [path, storage, says] of [['/tmp/x.bas', {}, /keeps only files in \/home\/web_user/], [HOME + '/x.bas', { state: 'unavailable', dirs: [], error: 'refused' }, /does not store files: refused/],
      [HOME + '/x.bas', { error: 'the files are not stored: no room' }, /no room/]]) {
      const world = new World(), tab = await new Tab(world, { storage }).start(), dir = path.slice(0, -6);
      tab.types('PRINT 1\n');
      tab.saves('PRINT 1\n', path);
      await tab.stored();
      check(path + ': told', tab.told.join(), says);
      await tab.put('PRINT 2\n', dir, 'x.bas');
      check(path + ': the records after a change', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
      tab.unsaved.none('');
      await tab.stored();
      check(path + ': after New and No', world.texts(), ['PRINT 1\n']);
      // Undo, back into the program before
      await tab.put('PRINT 3\n');
      check(path + ': after Undo', world.texts(), ['PRINT 1\n', 'PRINT 3\n']);
      tab.types('PRINT 4\n', dir, 'x.bas');
      tab.saves('PRINT 4\n', path);
      await tab.stored();
      check(path + ': after a newer save', world.texts(), ['PRINT 4\n']);
      check(path + ': told once', tab.told.length, 1);
    }
  },
  async 'a saved version is there after a recovery of what was changed since'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.saves('PRINT 1\n', '/tmp/x.bas');
    await tab.put('PRINT 2\n', '/tmp', 'x.bas');
    await tab.ends();
    const next = await new Tab(world, { session: tab.session }).start();
    check('folder and name', await next.yes(), '/tmp\nx.bas\n');
    next.types('PRINT 2\n', '/tmp', 'x.bas');
    await next.stored();
    check('the records', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    next.saves('PRINT 2\n', HOME + '/x.bas');
    await next.stored();
    check('the records after Save in a kept folder', world.texts(), []);
  },
  // The kept files are those of browser.js here. A tab with a page made before #900 stores its whole state
  async 'a saved file that a tab with an older page removes'() {
    const store = new Store(), old = new FilesTab(store, true), files = new FilesTab(store);
    const world = new World(), tab = new Tab(world);
    tab.storage = files.storage;
    await tab.start();
    const save = (text) => {
      files.write('x.bas', text);
      files.asks();
      tab.saves(text, HOME + '/x.bas');
    };
    await tab.put('PRINT 1\n', HOME, 'x.bas');
    check('the record', world.texts(), ['PRINT 1\n']);
    // the older page is first at the database
    old.write('y.bas', 'y');
    old.asks();
    save('PRINT 1\n');
    await world.advance(200);
    check('while the file waits', [world.texts(), store.files()], [['PRINT 1\n'], {}]);
    await files.stored();
    await tab.stored();
    check('stored', [world.texts(), store.files()], [[], { 'x.bas': 'PRINT 1\n', 'y.bas': 'y' }]);
    await old.save('y.bas', 'y again');
    check('removed', store.files(), { 'y.bas': 'y again' });
    await tab.put('PRINT 2\n', HOME, 'x.bas');
    check('a change is in a record, whatever is stored', world.texts(), ['PRINT 2\n']);
    // the next write-back is of another file
    await files.save('z.bas', 'z');
    await tab.stored();
    check('the saved text is back, and the record stays', [world.texts(), store.files()], [['PRINT 2\n'], { 'x.bas': 'PRINT 1\n', 'y.bas': 'y again', 'z.bas': 'z' }]);
    await old.save('y.bas', 'y');
    save('PRINT 2\n');
    await files.stored();
    await tab.stored();
    check('saved after the older page', [world.texts(), store.files()], [[], { 'x.bas': 'PRINT 2\n', 'y.bas': 'y', 'z.bas': 'z' }]);
  },
  async 'the same text saved again where the browser keeps it'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.saves('PRINT 1\n', '/tmp/x.bas');
    await tab.stored();
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    await tab.stored();
    check('the records', world.texts(), []);
  },
  async 'a change after a save is not deleted with it'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.storage.busy = true;
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    tab.types('PRINT 2\n', HOME, 'x.bas');
    tab.storage.busy = false;
    await tab.stored();
    check('the record', world.texts(), ['PRINT 2\n']);
  },
  async 'a write that failed before a save'() {
    const world = await left('PRINT 0\n'), tab = await new Tab(world).start();
    await tab.yes();
    world.refuse = refused('put');
    await tab.put('PRINT 1\n');
    tab.storage.busy = true;
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    await world.step();
    world.refuse = () => null;
    tab.storage.busy = false;
    await tab.stored();
    check('the records', world.texts(), []);
  },

  // What another page does between the first look and the lock
  async 'a record is read again under its lock'() {
    const world = await left('PRINT 1\n');
    world.before = (what) => { if (what === 'get') for (const r of world.records.values()) Object.assign(r, { entry: entry('PRINT 2\n'), text: bytes('PRINT 2\n') }); };
    check('a newer text', [...(await new Tab(world).start()).asks()], [...entry('PRINT 2\n')]);
    const deleted = await left('PRINT 1\n');
    let looked = false;
    deleted.before = (what) => { looked ||= what === 'getAll'; };
    const tab = new Tab(deleted), started = tab.unsaved.start();
    while (!looked)
      await deleted.step();
    deleted.records = new Map();
    await deleted.during(started);
    check('a deleted one', tab.asks(), null);
    const held = await left('PRINT 1\n');
    held.locks.set(PLACE + ' ' + [...held.records.keys()][0], {});
    check('one of an open tab', (await new Tab(held).start()).asks(), null);
  },

  // What the browser refuses
  async 'without locks'() {
    for (const locks of [null, 'refused']) {
      const world = new World(), a = await new Tab(world, { locks }).start();
      check('told', a.told.join(), /does not let the page tell its tabs apart/);
      await a.put('PRINT 1\n');
      // both are open, and the text of a is recovered in b
      const b = await new Tab(world, { locks }).start();
      check('it is offered', !!b.asks(), true);
      await b.yes();
      await b.put('PRINT 1\n');
      await a.put('PRINT 2\n');
      b.saves('PRINT 1\n', HOME + '/x.bas');
      await b.stored();
      check('after a save in the other tab', world.texts(), ['PRINT 2\n']);
      const c = await new Tab(world, { locks }).start();
      c.unsaved.none('');
      c.offers[0].close();
      await c.put('PRINT 3\n');
      check('after No, Close and a change', world.texts(), ['PRINT 2\n', 'PRINT 3\n']);
      const d = await new Tab(world, { locks, files: { [HOME + '/']: 'PRINT 2\n' } }).start();
      d.unsaved.none('');
      d.offers[0].buttons.Delete();
      await d.stored();
      check('after Delete', world.records.size, 1);
      const e = await new Tab(world, { locks }).start();
      e.unsaved.none('');
      await (e.text(e.offers[0]) === 'PRINT 2\n' ? a : c).put('PRINT 4\n');
      e.offers[0].buttons.Delete();
      await e.stored();
      check('after Delete of a text that the other tab has changed', world.texts(), ['PRINT 4\n']);
      const other = await new Tab(await left('PRINT 1\n'), { locks, files: { [HOME + '/x.bas']: 'PRINT 1\n' } }).start();
      await other.stored();
      check('nothing is deleted that was not offered', other.world.texts(), ['PRINT 1\n']);
    }
  },
  async 'without sessionStorage'() {
    const no = () => { throw new Error('refused'); };
    const world = await left('PRINT 1\n'), tab = await new Tab(world, { session: { getItem: no, setItem: no } }).start();
    check('it is offered', !!tab.asks(), true);
    await tab.yes();
    await tab.put('PRINT 1\n');
    check('the record', world.texts(), ['PRINT 1\n']);
  },
  async 'a refused delete after a save'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    world.refuse = refused('delete');
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    await tab.stored();
    check('told', tab.told.join(), /could not delete[^]*may offer it at the next visit[^]*no room/);
    world.refuse = () => null;
    tab.hide();
    await tab.stored();
    check('the record after another try', world.texts(), []);
  },
  async 'text that is not stored is told, and again after it was'() {
    const world = new World(), tab = await new Tab(world).start();
    for (const n of [1, 2]) {
      for (const text of ['a\n', 'b\n']) {
        world.refuse = refused('put');
        await tab.put(text);
        check('told', tab.told.length, n);
      }
      world.refuse = () => null;
      tab.hide();
      await tab.stored();
      check('the record after another try', world.texts(), ['b\n']);
    }
    for (const what of ['open', 'getAll', 'get']) {
      const broken = await left('PRINT 1\n');
      broken.refuse = refused(what);
      const start = await new Tab(broken).start();
      check('told when the records cannot be read, ' + what, start.told.join(), /could not read the text[^]*stays in this browser[^]*no room/);
      start.unsaved.none('');
      await start.stored();
      check('they stay, ' + what, broken.texts(), ['PRINT 1\n']);
    }
  },
  async 'the newest text is on its way when the page goes, whatever is before it'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.hide();
    tab.types('PRINT 2\n');
    const before = world.begun;
    tab.window.dispatchEvent(new Event('pagehide'));
    await tab.ends();
    check('begun before the page is gone', world.begun, before + 1);
    while (world.jobs.length)
      await world.step();
    check('the record', world.texts(), ['PRINT 2\n']);
  },

  // The answer No
  async 'a large text, which comes after the end of its transaction'() {
    const world = await left('PRINT 1\n');
    world.late = () => true;
    const tab = await new Tab(world).start();
    check('it is offered', [...tab.asks() ?? []], [...entry('PRINT 1\n')]);
    check('told', tab.told, []);
    world.late = () => new Error('it cannot be read');
    const other = await new Tab(Object.assign(await left('PRINT 1\n'), { late: world.late })).start();
    check('told when it does not come', other.told.join(), /could not read the text[^]*it cannot be read/);
    check('and it stays', other.world.texts(), ['PRINT 1\n']);
  },
  async 'a database that does not answer keeps nobody out, and nothing is lost'() {
    for (const what of ['open', 'getAll', 'get']) {
      const world = await left('PRINT 1\n'), begun = world.now;
      world.stuck = (asked) => asked === what;
      const tab = await new Tab(world).start();
      check('the IDE starts, ' + what, world.now - begun >= 10000 && world.now - begun < 11000, true);
      check('without a question, ' + what, tab.asks(), null);
      check('told, ' + what, tab.told.join(), /could not read the text[^]*did not answer in 10 seconds/);
      world.stuck = () => false;
      if (what === 'open') {
        await tab.ends();
      } else {
        await tab.put('PRINT 2\n');
        check('the new text is kept beside it, ' + what, world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
        tab.unsaved.none('');
        await tab.stored();
        await tab.ends();
      }
      check('it stays, ' + what, world.texts(), ['PRINT 1\n']);
      check('the next visit asks, ' + what, [...(await new Tab(world).start()).asks() ?? []], [...entry('PRINT 1\n')]);
    }
  },
  async 'an answer that comes too late changes nothing'() {
    for (const what of ['getAll', 'get']) {
      const world = await left('PRINT 1\n'), tab = new Tab(world);
      let answer = null;
      const { soon } = tab;
      // the end of the transaction that read, once it is asked for
      world.before = (asked) => { if (asked === what) tab.soon = (fn) => { answer = () => soon.call(tab, fn); tab.soon = soon; }; };
      await tab.start();
      world.before = () => {};
      check('told, ' + what, tab.told.length, 1);
      answer();
      await turn();
      while (world.jobs.length)
        await world.step();
      check('no question, ' + what, tab.asks(), null);
      check('no box, ' + what, tab.offers.length, 0);
      check('no lock is held, ' + what, world.locks.size, 0);
      check('it stays, ' + what, world.texts(), ['PRINT 1\n']);
    }
  },
  async 'a database that does not answer after Yes: the IDE gets the text'() {
    const world = await left('PRINT 1\n'), tab = await new Tab(world).start();
    world.stuck = (asked) => asked === 'get';
    check('folder and name', await tab.yes(), HOME + '\nx.bas\n');
    check('told', tab.told.join(), /does not let the page keep text[^]*did not answer in 10 seconds/);
  },
  async 'a record that cannot be read is for the other tabs'() {
    const world = await left('PRINT 1\n');
    world.refuse = refused('get');
    const first = await new Tab(world).start();
    check('told', first.told.join(), /could not read the text[^]*no room/);
    world.refuse = () => null;
    check('another tab asks, the first is open', [...(await new Tab(world).start()).asks() ?? []], [...entry('PRINT 1\n')]);

    // the page was left during the read that fails, and has the lock again when it does
    const declined = await left('PRINT 1\n'), id = [...declined.records.keys()][0], page = await new Tab(declined).start();
    page.unsaved.none('');
    await page.leave();
    await page.comesBack();
    const failed = declined.jobs.shift(), lock = () => declined.locks.get(PLACE + ' ' + id) === page;
    check('the lock for the first read', lock(), true);
    await page.leave();
    check('left', lock(), false);
    page.state = 'open';
    page.window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted: true }));
    await turn();
    declined.refuse = refused('get');
    await failed();
    await turn();
    check('the lock for the second read, after the first has failed', lock(), true);
  },
  async 'while the database does not answer, one write waits, and then the newest text is stored'() {
    for (const what of ['open', 'put']) {
      const world = await left('PRINT 1\n'), tab = new Tab(world);
      // with a database that does not open the IDE starts without an answer
      if (what === 'open')
        world.pause = world.now + 40000;
      await tab.start();
      world.pause = world.now + 20000;
      const { writes } = tab;
      let puts = 0;
      world.before = (asked) => { puts += asked === 'put'; };
      for (let n = 0; n < 10; n++) {
        tab.types(`v${n}\n`);
        await world.advance(1000);
      }
      check('writes that wait, ' + what, tab.writes - writes, what === 'open' ? 0 : 1);
      // not hidden, and nothing is typed any more
      await tab.stored();
      check('the texts that were written, ' + what, puts, 2);
      check('the records, ' + what, world.texts(), ['PRINT 1\n', 'v9\n']);
      check('no message of a write, ' + what, tab.told.length, what === 'open' ? 1 : 0);
    }
    const world = new World(), tab = await new Tab(world).start();
    world.pause = world.now + 20000;
    tab.types('v1\n');
    await world.advance(1500);
    tab.types('v2\n');
    await world.advance(1500);
    const { writes } = tab;
    await tab.leave();
    check('the newest is on its way when the page is left', tab.writes, writes + 1);
    await tab.ends();
    world.pause = 0;
    while (world.jobs.length)
      await world.step();
    check('and is stored', world.texts(), ['v2\n']);
  },
  async 'a text that waits for Delete in the box is stored after it'() {
    const world = await left('PRINT 1\n'), tab = await new Tab(world).start();
    tab.unsaved.none('');
    world.pause = world.now + 5000;
    tab.offers[0].buttons.Delete();
    tab.types('v1\n');
    await world.advance(1500);
    check('it waits', tab.writes, 0);
    world.pause = 0;
    await world.step();
    // the page is not hidden, and nothing else is typed
    for (let s = 0; s < 20; s++) {
      await world.advance(1000);
      while (world.jobs.length)
        await world.step();
    }
    check('the record', world.texts(), ['v1\n']);
  },
  async 'a text that waits is stored after all of the writes before it'() {
    const world = new World(), tab = await new Tab(world).start();
    world.pause = world.now + 20000;
    tab.types('v1\n');
    await world.advance(1100);
    tab.types('v2\n');
    tab.hide();
    tab.types('v3\n');
    await world.advance(1100);
    check('the writes', tab.writes, 2);
    world.pause = 0;
    await world.step();
    check('after the first', [tab.writes, world.texts()], [2, ['v1\n']]);
    await world.step();
    check('after the second', [tab.writes, world.texts()], [3, ['v2\n']]);
    await tab.stored();
    check('the record', world.texts(), ['v3\n']);
  },
  async 'after a text that waited there is one write a second again'() {
    const world = new World(), tab = await new Tab(world).start();
    world.pause = world.now + 20000;
    for (const text of ['v1\n', 'v2\n']) {
      tab.types(text);
      await world.advance(1100);
    }
    world.pause = 0;
    await tab.stored();
    tab.types('v3\n');
    await world.advance(1100);
    check('the writes', tab.writes, 3);
    tab.types('v4\n');
    await world.step();
    check('not as soon as the one before has ended', [tab.writes, world.texts()], [3, ['v3\n']]);
    await world.advance(1100);
    check('but after its second', tab.writes, 4);
  },
  async 'a write that fails while a newer text waits'() {
    const world = new World(), tab = await new Tab(world).start();
    world.pause = world.now + 5000;
    for (const text of ['v1\n', 'v2\n']) {
      tab.types(text);
      await world.advance(1500);
    }
    world.refuse = refused('put');
    world.pause = 0;
    await world.step();
    world.refuse = () => null;
    await tab.stored();
    check('the record', world.texts(), ['v2\n']);
  },
  async 'the 10 seconds of a recovery begin when the IDE has the text'() {
    for (const [lived, tries] of [[5000, 1], [12000, 0]]) {
      const world = await left('PRINT 1\n'), tab = await new Tab(world).start(), begun = world.now;
      world.pause = world.now + 9000;
      await tab.yes();
      check('the wait', world.now - begun >= 9000 && world.now - begun < 10000, true);
      await world.advance(lived);
      while (world.jobs.length)
        await world.step();
      await tab.ends();
      check(`the tries after ${lived} ms with the text`, [...world.records.values()].map((r) => r.tries), [tries]);
    }
  },
  async 'after a wait that was too long no record is asked for, and none is kept from the other tabs'() {
    const world = await left('PRINT 1\n'), tab = new Tab(world);
    let gets = 0;
    world.before = (what) => { gets += what === 'get'; };
    world.pause = world.now + 15000;
    await tab.start();
    check('told', tab.told.length, 1);
    await world.advance(6000);
    while (world.jobs.length)
      await world.step();
    check('records that were asked for', gets, 0);

    // a changed text with the version that was saved before, whose file the browser does not have
    const two = new World(), maker = await new Tab(two, { storage: { error: 'no room' } }).start();
    maker.types('v1\n');
    maker.saves('v1\n', HOME + '/x.bas');
    await maker.stored();
    await maker.put('v2\n', HOME, 'x.bas');
    await maker.ends();
    const version = [...two.records.values()].find((r) => string(r.text) === 'v1\n').id, page = await new Tab(two).start();
    check('the changed text is offered', [...page.asks() ?? []], [...entry('v2\n')]);
    const { step } = two;
    // the database pauses once the page has the lock, before it reads
    two.step = function () {
      if (this.locks.get(PLACE + ' ' + version) === page && !this.paused) {
        this.paused = true;
        this.pause = this.now + 15000;
        return turn();
      }
      return step.call(this);
    };
    await page.yes();
    check('told that it took too long', page.told.join(), /did not answer in 10 seconds/);
    check('the version was asked for', two.paused, true);
    await two.advance(6000);
    while (two.jobs.length)
      await two.step();
    check('the lock of the version', two.locks.has(PLACE + ' ' + version), false);
    check('it stays', two.texts(), ['v1\n', 'v2\n']);
  },
  async 'No deletes nothing at once'() {
    for (const way of ['Delete', 'Close']) {
      const world = await left('PRINT 1\n'), tab = await new Tab(world).start();
      tab.unsaved.none('');
      await tab.stored();
      check('the record', world.texts(), ['PRINT 1\n']);
      const box = tab.offers[0];
      check('the box', box?.text, /chose not to recover the unsaved program, x\.bas,/);
      check('its text', tab.text(box), 'PRINT 1\n');
      check('the name of the download', tab.got, 'x.bas: PRINT 1\n');
      await tab.put('PRINT 2\n');
      check('the records while the box is open', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
      if (way === 'Delete')
        box.buttons.Delete();
      else
        box.close();
      await tab.stored();
      check(way, world.texts(), way === 'Delete' ? ['PRINT 2\n'] : ['PRINT 1\n', 'PRINT 2\n']);
      check('the box is closed', box.open, false);
      await tab.put('PRINT 3\n');
      check(way + ' and another text', world.texts(), ['PRINT 3\n']);
    }
  },
  async 'a recovery, and at the next visit No, Close and typing'() {
    for (const locks of [true, null]) {
      const world = await left('PRINT 1\n'), a = await new Tab(world, { locks }).start();
      await a.yes();
      await a.put('PRINT 2\n');
      // without locks the page that left the first text may be open
      const both = locks ? ['PRINT 2\n'] : ['PRINT 1\n', 'PRINT 2\n'];
      check('after the recovery', world.texts(), both);
      await a.ends();
      const b = await new Tab(world, { locks }).start();
      b.unsaved.none('');
      b.offers[0].close();
      await b.stored();
      check('after No and Close', world.texts(), both);
      await b.put('PRINT 3\n');
      check('after typing', world.texts(), locks ? ['PRINT 3\n'] : [...both, 'PRINT 3\n']);
      b.saves('PRINT 3\n', HOME + '/x.bas');
      await b.stored();
      check('after a save', world.texts(), locks ? [] : both);
    }
  },
  async 'No, and a change before the IDE says anything else'() {
    const world = await left('PRINT 1\n'), tab = await new Tab(world).start();
    await tab.put('PRINT 2\n');
    check('the box', tab.offers.length, 1);
    check('the records', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
  },

  // What a record says
  async 'places in the text are put right'() {
    const most = 2147483647, wrong = entry('one\ntwo\n', { 0: most, 1: 0, 2: -1, 3: most, 4: 1, 5: 1, 6: 3, 8: 7, 9: most, marks: [3, 1, 2, most] });
    check('all wrong', [...(await new Tab(await left('one\ntwo\n', { entry: wrong })).start()).asks()], [...entry('one\ntwo\n', { marks: [1, 1, 2, 1] })]);
    const right = entry('one\ntwo\n', { 1: 2, 2: 4, 3: 2, 4: 1, 5: 2, 6: 2, marks: [2, 3] });
    check('all right', [...(await new Tab(await left('one\ntwo\n', { entry: right })).start()).asks()], [...right]);
  },
  async 'folders and names that are not taken'() {
    for (const [path, file, want] of [['/app/settings', 'config.ini', '\n\n'], ['/app//settings/', 'config.ini', '\n\n'], ['/app/internal/temp', 'x.bas', '\n\n'], [['/tmp'], 'x.bas', '\n\n'],
      [HOME, { toString: 'x' }, HOME + '\n\n'], [HOME, '../x.bas', HOME + '\n\n'], [HOME, '..', HOME + '\n\n'], [HOME + '/../../app', 'x.bas', '\n\n'], ['/dev', 'x', '\n\n'],
      ['/not/there', 'x.bas', '\n\n'], ['sub', 'x.bas', '\n\n'], [HOME, 'x\ny', HOME + '\n\n'], [null, null, '\n\n'], ['/app', 'x.bas', '/app\nx.bas\n']]) {
      const tab = await new Tab(await left('PRINT 1\n', { path, name: file })).start();
      check(JSON.stringify([path, file]), await tab.yes(), want);
    }
  },
  async 'texts that the IDE does not get'() {
    for (const change of [{ format: 'another' }, { tries: 2 }, { entry: entry('one\n').slice(0, -1) }, { entry: 'text' }]) {
      const world = await left('PRINT 1\n', change), tab = await new Tab(world).start();
      check('a question', tab.asks(), null);
      check('the box', tab.offers.map((o) => o.text).join(), /could not be recovered\. Its text stays/);
      tab.offers[0].close();
      await tab.put('PRINT 2\n');
      check('it stays after Close', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    }
  },
  async 'a recovery that ends the page, twice'() {
    const world = await left('PRINT 1\n');
    for (const asks of [true, true, false]) {
      const tab = await new Tab(world).start();
      check('a question', !!tab.asks(), asks);
      if (asks)
        await tab.yes();
      await tab.ends();
    }
    const lives = await left('PRINT 1\n', { tries: 1 }), tab = await new Tab(lives).start();
    await tab.yes();
    await tab.put('PRINT 1\n');
    check('the tries of a page that lives', [...lives.records.values()].map((r) => r.tries), [0]);
  },

  // A page that the browser keeps for Back
  async 'Back to a page whose text another page has recovered'() {
    for (const second of ['open', 'left']) {
      const world = new World(), first = await new Tab(world).start();
      first.types('v1\n');
      await first.leave();
      const next = await new Tab(world, { session: first.session }).start();
      check('it is offered', !!next.asks(), true);
      await next.yes();
      await next.put('v1 and v2\n');
      if (second === 'left')
        await next.leave();
      await first.comesBack();
      await first.stored();
      check('the records, the second page ' + second, world.texts(), ['v1\n', 'v1 and v2\n']);
      await first.put('v3\n');
      check('the records after a change', world.texts(), ['v1 and v2\n', 'v3\n']);
    }
  },
  async 'Back, and a change at once, while another page asks about what was declined here'() {
    const world = await left('PRINT 1\n'), first = await new Tab(world).start();
    first.unsaved.none('');
    first.offers[0].close();
    await first.leave();
    const next = await new Tab(world).start();
    check('a question', !!next.asks(), true);
    first.state = 'open';
    first.window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted: true }));
    await first.put('PRINT 2\n');
    check('the records', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
  },
  async 'Back to a page with an open box'() {
    for (const answer of ['Yes', 'none']) {
      const world = await left('PRINT 1\n'), first = await new Tab(world).start();
      first.unsaved.none('');
      await first.leave();
      const next = await new Tab(world).start();
      if (answer === 'Yes') {
        await next.yes();
        await next.put('PRINT 1\n');
      }
      await first.comesBack();
      await first.stored();
      check('the box, ' + answer, first.offers[0].open, false);
      await first.put('PRINT 2\n');
      check('the records, ' + answer, world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    }
  },
};

// The ADR's rules with random events in one to three tabs. The events are what a person, the IDE and the browser do.
// Each text is written once. parents: from which text each was made. Of each page: saved, the versions that it saved,
// with where, and which save of the same program or file came next; refused, the texts that the person did not want there; byHand,
// those of them with the button Delete
async function order(seed, say) {
  let state = seed;
  const random = (n) => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) % n;
  };
  const one = (list) => list[random(list.length)];
  // given: how often its maker had been left when it got the lock of a record, before the write, which can wait. What a
  // page made before it was left is for any
  const world = new World(), locks = random(4) ? true : null, most = 1 + random(3), parents = new Map(), seen = new Set(), maker = new Map(), given = new Map(), disk = new Map(), kept = new Set(), thrown = new Set();
  say(`${most} pages, ${locks ? 'locks' : 'no locks'}`);
  const text = (parent) => { const t = `T${parents.size}\n`; parents.set(t, parent); return t; };
  const from = (t, old) => { for (; t; t = parents.get(t)) if (t === old) return true; return false; };
  // whether now is a newer save of the version t: to its file, or of the program that was in it, and so on
  const replaced = (page, t, now) => {
    for (let v = page.saved.get(t); v; v = page.saved.get(v.next))
      if (v.next === now)
        return true;
    return false;
  };
  world.late = () => seed % 2 === 1;
  const wrong = (rule, t) => { throw new Error(`${rule}: ${JSON.stringify(t)}`); };
  let tabs = [], sessions = [];

  world.changed = (page, before, after) => {
    const texts = new Map([...after].map(([id, r]) => [id, string(r.text)]));
    for (const [id, t] of texts) {
      seen.add(t);
      if (!before.has(id)) {
        maker.set(id, page);
        given.set(id, world.first.get(PLACE + ' ' + id) ?? world.writer);
      }
      else if (maker.get(id) !== page && string(before.get(id).text) !== t)
        wrong('2: a page wrote the text of a record of another', t);
    }
    for (const [id, r] of before) {
      const t = string(r.text), version = page.saved.get(t);
      if (texts.get(id) === t)
        continue;
      const newer = [...kept, ...[...texts].filter(([other]) => maker.get(other) === page).map(([, now]) => now)];
      if (!page.refused.has(t) && !newer.some((now) => now === t || (version ? replaced(page, t, now) : from(now, t) || [...page.saved.keys()].some((v) => from(v, t) && replaced(page, v, now)))))
        wrong('1: a record was deleted', t);
      if (!texts.has(id) && maker.get(id) !== page && maker.get(id)?.state === 'open' && maker.get(id).visits === given.get(id) && !page.byHand.has(t))
        wrong('3: a page deleted the record of an open one', t);
    }
  };
  // The person does not want what was changed since the last save, or since the recovery and that text
  const refuse = (tab, last = tab.unsafe) => {
    for (let t = last; t && !tab.saved.has(t); t = t === tab.recovered ? null : parents.get(t))
      tab.refused.add(t);
  };

  const events = {
    change(tab) {
      tab.screen = tab.unsafe = text(tab.screen === '' ? tab.cut : tab.screen);
      // the text before an empty editor may go only now
      refuse(tab, tab.before);
      tab.before = null;
      say(`  ${JSON.stringify(tab.screen)}`);
      tab.types(tab.screen, tab.path, tab.file);
    },
    empty(tab) {
      if (tab.screen === '' || tab.screen === null)
        return;
      Object.assign(tab, { before: tab.unsafe ?? tab.before, cut: tab.screen, screen: '', unsafe: null });
      if (random(2))
        tab.unsaved.none();
      else
        tab.types(' \n\n', tab.path, tab.file);
    },
    save(tab) {
      const path = one([HOME, HOME, '/tmp']), file = one(['a', 'b']), where = path + '/' + file;
      if (tab.unsafe) {
        for (const v of tab.saved.values())
          if ([where, tab.path + '/' + tab.file].includes(v.where))
            v.next ??= tab.unsafe;
        tab.saved.set(tab.unsafe, { where });
      }
      Object.assign(tab, { path, file });
      tab.storage.busy ||= path === HOME;
      tab.stale ||= path === HOME;
      const t = tab.screen ?? (tab.screen = text(null));
      say(`  ${where} ${JSON.stringify(t)}`);
      tab.unsafe = null;
      tab.saves(t, where);
    },
    // the browser stores the files, or it does not
    files(tab) {
      if (!tab.stale)
        return;
      tab.stale = tab.storage.busy = false;
      if (random(3)) {
        for (const [path, data] of tab.files)
          if (path.startsWith(HOME + '/')) {
            disk.set(path, string(data));
            kept.add(string(data));
          }
        tab.storage.error = '';
      } else
        tab.storage.error = 'the files are not stored';
    },
    again(tab) {
      if (!tab.unsafe)
        tab.unsaved.none(tab.screen === '' ? undefined : '');
    },
    new(tab) {
      refuse(tab);
      Object.assign(tab, { screen: null, unsafe: null, path: HOME, file: '' });
      tab.unsaved.none('');
    },
    hide: (tab) => tab.hide(),
    leave: (tab) => tab.leave(),
    end: (tab) => tab.ends(),
    box(tab) {
      const box = one(tab.offers.filter((b) => b.open)), t = box && tab.text(box);
      if (!box)
        return;
      if (random(2)) {
        tab.refused.add(t);
        tab.byHand.add(t);
        thrown.add(t);
        box.buttons.Delete();
      } else {
        if (/chose not/.test(box.text))
          tab.refused.add(t);
        box.close();
      }
    },
    fail() {
      const what = one(['put', 'delete', 'get', 'getAll', 'open', '', '', '', '']);
      world.refuse = what ? refused(what) : () => null;
    },
    async time() {
      await world.advance(one([10, 100, 1500, 12000]));
    },
    async database() {
      for (let i = random(4); i >= 0 && world.now >= world.pause; i--)
        await world.step();
    },
    pause() {
      world.pause = world.now + one([2000, 8000, 15000]);
    },
    // for seconds, with a database that does nothing: one write at most is added to those that wait
    async typing(tab) {
      world.pause = Math.max(world.pause, world.now + 4000);
      const { writes } = tab;
      for (let n = 0; n < 3; n++) {
        events.change(tab);
        await world.advance(1100);
      }
      if (tab.writes > writes + 1)
        wrong('a second of typing has added a write to one that waits', tab.unsafe);
    },
  };
  const visit = async (session) => {
    const tab = new Tab(world, { session, locks, files: Object.fromEntries(disk) });
    Object.assign(tab, { screen: null, unsafe: null, path: HOME, file: '', stale: false });
    tabs.push(tab);
    await tab.start();
    const asks = tab.asks(), t = asks && /T\d+/.exec(string(asks))[0] + '\n';
    const answer = asks ? one(['yes', 'yes', 'yes', 'no', 'change', 'end']) : 'none';
    say(`  ${answer} ${JSON.stringify(t)}`);
    if (answer === 'yes') {
      const [path, file] = (await tab.yes()).split('\n');
      // with a changed text comes the version that was saved before; two records can have the text, and the version
      // of one can be gone; the page has the lock of the one that it got
      const afters = [...world.records.values()].filter((r) => string(r.text) === t && world.records.has(r.after)).map((r) => r.after);
      const version = world.records.get(afters.find((id) => world.locks.get(PLACE + ' ' + id) === tab) ?? afters[0]);
      if (version)
        tab.saved.set(string(version.text), { where: version.path + '/' + version.name });
      Object.assign(tab, { screen: t, unsafe: t, recovered: t, path: path || HOME, file });
      tab.types(t, tab.path, file);
    } else if (answer === 'end')
      await tab.ends();
    else
      answer === 'change' ? events.change(tab) : tab.unsaved.none('');
    return tab;
  };
  // rule 4: with a browser that does everything again, each text that is to be kept has had a record, or its file
  const quiet = async () => {
    world.refuse = () => null;
    world.pause = 0;
    for (const tab of tabs.filter((page) => page.state === 'open')) {
      if (tab.stale)
        events.files(tab);
      tab.hide();
      await tab.stored();
      const has = [...world.records.values()].some((r) => string(r.text) === tab.unsafe);
      if (tab.unsafe && !has && !thrown.has(tab.unsafe))
        wrong('4: the text of an open page has no record', tab.unsafe);
      if (tab.before && !thrown.has(tab.before) && ![...world.records.values()].some((r) => string(r.text) === tab.before))
        wrong('4: the text before an empty one has no record', tab.before);
      const saved = [...tab.saved.keys()];
      for (const [i, t] of saved.entries())
        if (!seen.has(t) && !kept.has(t) && i === saved.length - 1)
          wrong('4: a saved text has had no record', t);
    }
    // nor does a page keep a text from the others that it has neither given to the IDE nor offered
    for (const [id, r] of world.records) {
      const tab = world.locks.get(PLACE + ' ' + id), t = string(r.text);
      if (tab && maker.get(id) !== tab && t !== tab.recovered && !tab.saved.has(t) && !tab.offers.some((b) => tab.text(b) === t))
        wrong('a page has the lock of a record that it does not use', t);
    }
  };

  for (let i = 0; i < 60; i++) {
    const open = tabs.filter((tab) => tab.state === 'open'), cached = tabs.filter((tab) => tab.state === 'left');
    if (open.length < most && (!open.length || !random(6))) {
      const back = cached.length && random(2) ? one(cached) : null;
      if (back) {
        say('back ' + tabs.indexOf(back));
        await back.comesBack();
      } else {
        const session = sessions.length && random(3) ? one(sessions) : new Map();
        sessions.push(session);
        say('visit ' + tabs.length);
        await visit(session);
      }
    } else {
      const event = one(['change', 'change', 'change', 'empty', 'save', 'save', 'files', 'files', 'again', 'new', 'hide', 'leave', 'end', 'box', 'box', 'fail', 'pause', 'typing', 'time', 'time', 'database', 'database', 'database', 'quiet']), tab = one(open);
      say(`${event} ${tabs.indexOf(tab)}`);
      await (event === 'quiet' ? quiet() : events[event](tab));
    }
    await turn();
    say(`    ${JSON.stringify(world.texts())}`);
  }
  await quiet();
  // and what is left in the browser is offered in time, when all pages are gone
  for (const tab of tabs)
    await tab.ends();
  if (!locks)
    return;
  while (world.jobs.length)
    await world.step();
  while (world.records.size) {
    const tab = await new Tab(world, { files: Object.fromEntries(disk) }).start();
    if (tab.asks())
      tab.unsaved.none('');
    await tab.stored();
    if (!tab.offers.length && world.records.size)
      wrong('texts that are not offered', world.texts());
    for (const r of world.records.values())
      tab.refused.add(string(r.text));
    tab.offers.forEach((b) => b.buttons.Delete());
    await tab.stored();
    await tab.ends();
  }
}

const only = Number(process.argv[2]), ORDERS = Number(process.env.ORDERS) || 1000;
if (only)
  await order(only, console.log);
else {
  for (name of Object.keys(tests))
    try {
      await tests[name]();
    } catch (e) {
      check('no exception', e.stack, '');
    }
  name = 'random orders';
  for (let seed = 1; seed <= ORDERS && failures < 3; seed++) {
    const steps = [];
    name = 'random orders, seed ' + seed;
    try {
      await order(seed, (s) => steps.push(s));
      checks++;
      if (seed <= 300) {
        const again = [];
        await order(seed, (s) => again.push(s));
        check('the same steps in a second run', again.join('\n') === steps.join('\n'), true);
      }
    } catch (e) {
      check(`after ${steps.length} steps`, e.stack.split('\n').slice(0, 3).join(' '), '');
    }
  }
}
console.log(`web-ide-unsaved-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
