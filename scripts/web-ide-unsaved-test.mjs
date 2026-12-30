// tools/web-ide/unsaved.mjs (docs/adr/1762-*.md) with stand-ins for the browser, the IDE's files and the page's
// panel. What needs a browser or the IDE itself is in scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-unsaved-test.mjs
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
const HOME = '/home/web_user';
globalThis.location = { href: 'http://localhost/apps/ide/index.html' };
const PLACE = 'qbooster:/apps/ide/:unsaved';
const { Unsaved } = await import('../tools/web-ide/unsaved.mjs');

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
const turn = () => new Promise((next) => setImmediate(next));
async function until(what, fn) {
  for (let i = 0; i < 400; i++) {
    if (fn())
      return;
    await new Promise((next) => setTimeout(next, 5));
  }
  check(what, 'did not happen', 'happened');
}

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

// The browser of one person: its database, its locks, and what of it fails
class World {
  records = new Map();
  locks = new Set();
  refuse = () => null;       // (what, id): the error of a request, or null
  before = () => {};         // called before each request
  gate = Promise.resolve();  // the database does nothing before
  last = Promise.resolve();
  begun = 0;

  database() {
    const world = this;
    const later = (request, result, error) => setImmediate(() => { Object.assign(request, { result, error }); (error ? request.onerror : request.onsuccess)?.(); });
    return {
      open(at) {
        check('the database', at, PLACE);
        const request = {}, error = world.refuse('open');
        later(request, { createObjectStore() {}, transaction: (stores, mode) => world.transaction(mode) }, error);
        return request;
      },
    };
  }

  transaction() {
    const world = this, asked = [], all = {}, ask = (what, value) => { const r = {}; asked.push([what, value, r]); return r; };
    world.begun++;
    all.objectStore = () => Object.fromEntries(['put', 'delete', 'get', 'getAll'].map((what) => [what, (value) => ask(what, value)]));
    world.last = world.last.then(() => world.gate).then(() => {
      const after = new Map(world.records);
      for (const [what, value, request] of asked) {
        world.before(what, value);
        all.error = world.refuse(what, value?.id ?? value);
        if (all.error)
          return all.onabort();
        if (what === 'put')
          after.set(value.id, structuredClone(value));
        else if (what === 'delete')
          after.delete(value);
        else
          request.result = structuredClone(what === 'get' ? world.records.get(value) : [...world.records.values()]);
      }
      if (asked.some(([what]) => what === 'put' || what === 'delete'))
        world.records = after;
      all.oncomplete();
    });
    return all;
  }

  manager() {
    const world = this;
    return {
      request(id, options, fn) {
        if (world.locks.has(id))
          return Promise.resolve(fn(null));
        world.locks.add(id);
        return Promise.resolve(fn({})).finally(() => world.locks.delete(id));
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
  storage = { state: 'persistent', dirs: [HOME], error: '', busy: false };

  constructor(world, { session = new Map(), files = {}, locks = world.manager(), storage } = {}) {
    Object.assign(this.storage, storage);
    this.world = world;
    this.session = session;
    this.files = new Map(Object.entries(files).map(([path, text]) => [path, bytes(text)]));
    this.document = Object.assign(new EventTarget(), { visibilityState: 'visible' });
    this.window = new EventTarget();
    this.locks = locks;
    this.use();
    this.unsaved = new Unsaved({
      tell: (text) => this.told.push(text),
      offer: (text, buttons, closed) => {
        const box = { text, buttons, open: true, close: () => { if (box.open) { box.open = false; closed(); } } };
        this.offers.push(box);
        return box.close;
      },
    });
  }

  // makes this tab's page the one that the globals are of
  use() {
    const { files, storage, session } = this, dirs = ['/', '/app', '/app/settings', '/app/internal', '/app/internal/temp', '/dev', '/tmp', HOME, HOME + '/sub'];
    globalThis.document = this.document;
    globalThis.window = this.window;
    globalThis.indexedDB = this.world.database();
    Object.defineProperty(globalThis, 'navigator', { configurable: true, value: { locks: this.locks } });
    globalThis.sessionStorage = session instanceof Map ? { getItem: (k) => session.get(k) ?? null, setItem: (k, v) => session.set(k, v) } : session;
    globalThis.Module = { qbrtState: () => ({ storage }) };
    globalThis.FS = {
      cwd: () => '/app',
      analyzePath: (path) => ({ exists: files.has(path) || dirs.includes(path) }),
      stat: (path) => ({ mode: files.has(path) ? 'file' : 'dir' }),
      isDir: (mode) => mode === 'dir',
      isFile: (mode) => mode === 'file',
      readFile: (path) => files.get(path).slice(),
      writeFile: (path, data) => files.set(path, typeof data === 'string' ? bytes(data) : data.slice()),
      open: (path) => files.get(path),
      read: (file, data, offset, length, position) => data.set(file.subarray(position, position + length), offset),
      close() {},
    };
  }

  async start() {
    await this.unsaved.start();
    return this;
  }

  // the text that the IDE asks about, or null
  asks() {
    return this.files.has('/app/settings/autosave.bin') ? this.files.get('/app/settings/undo.bin').slice(12) : null;
  }

  undo(text) {
    this.files.set('/app/settings/undo.bin', new Uint8Array([...new Uint8Array(12), ...entry(text)]));
  }

  types(text, path = HOME, file = '') {
    this.undo(text);
    this.unsaved.keep(13, path, file);
  }

  saves(text, path) {
    this.files.set(path, bytes(text));
    this.unsaved.written(path);
  }

  hide() {
    this.document.visibilityState = 'hidden';
    this.document.dispatchEvent(new Event('visibilitychange'));
  }

  leave() {
    this.window.dispatchEvent(new Event('pagehide'));
  }

  comesBack() {
    this.use();
    this.window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted: true }));
  }

  async stored() {
    await until('the page to store', () => this.unsaved.idle);
  }

  async yes() {
    await this.unsaved.recover('/app/internal/temp/web-ide.back');
    return string(this.files.get('/app/internal/temp/web-ide.back'));
  }
}

// a world with this text left behind in it; change: of its record
async function left(text, change = {}, path = HOME, file = 'x.bas') {
  const world = new World(), tab = await new Tab(world).start();
  tab.types(text, path, file);
  tab.hide();
  await tab.stored();
  world.locks.clear();
  for (const r of world.records.values())
    Object.assign(r, change);
  return world;
}

const refused = (what) => (asked) => (asked === what ? new Error('no room') : null);
const tests = {
  async 'a text that is left is offered with its folder and name'() {
    const tab = await new Tab(await left('PRINT 1\n', {}, HOME + '/sub')).start();
    check('the entry', [...tab.asks()], [...entry('PRINT 1\n')]);
    check('folder and name', await tab.yes(), HOME + '/sub\nx.bas\n');
    check('told', tab.told, []);
  },

  // 1: Save
  async 'the record stays until the browser has the file'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.storage.busy = true;
    tab.saves('Print 1\n', HOME + '/x.bas');
    await turn();
    await turn();
    check('while the file is stored', world.texts(), ['Print 1\n']);
    // the tab goes now: the file was not stored
    const again = new World();
    again.records = structuredClone(world.records);
    check('without the file', !!(await new Tab(again).start()).asks(), true);
    again.locks.clear();
    // or it was
    const next = await new Tab(again, { files: { [HOME + '/x.bas']: 'Print 1\n' } }).start();
    check('with the file', next.asks(), null);
    await next.stored();
    check('its record', again.texts(), []);
    tab.use();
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
    check('the record', world.texts(), ['PRINT 1\n']);
    check('told', tab.told.join(), /x\.bas is lost when this page goes[^]*offers it at the next visit[^]*no room/);
    // the IDE checks the same text again
    tab.undo('PRINT 1\n');
    tab.unsaved.none(13);
    // and then New
    tab.undo('\n');
    tab.unsaved.none(13);
    tab.types('PRINT 2\n');
    tab.hide();
    await tab.stored();
    check('the records after New', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    tab.types('PRINT 3\n', HOME, 'x.bas');
    tab.hide();
    await tab.stored();
    check('the records after a newer text of the file', world.texts(), ['PRINT 3\n']);
  },
  async 'a file in a folder that is not kept, and one without storage'() {
    for (const [path, storage, says] of [['/tmp/x.bas', {}, /not in a folder that this browser keeps[^]*\/home\/web_user/], [HOME + '/x.bas', { state: 'unavailable', dirs: [], error: 'refused' }, /does not store files: refused/]]) {
      const world = new World(), tab = await new Tab(world, { storage }).start();
      tab.types('PRINT 1\n');
      tab.saves('PRINT 1\n', path);
      await tab.stored();
      check(path + ': the record', world.texts(), ['PRINT 1\n']);
      check(path + ': told', tab.told.join(), says);
      tab.saves('PRINT 1\n', path);
      await tab.stored();
      check(path + ': told once', tab.told.length, 1);
    }
  },
  async 'a change after a save is not deleted with it'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    tab.storage.busy = true;
    tab.saves('PRINT 1\n', HOME + '/x.bas');
    tab.types('PRINT 2\n', HOME, 'x.bas');
    tab.storage.busy = false;
    tab.hide();
    await tab.stored();
    check('the record', world.texts(), ['PRINT 2\n']);
  },

  // 2: what another tab does between the first look and the lock
  async 'a record is read again under its lock'() {
    const world = await left('PRINT 1\n');
    world.before = (what) => { if (what === 'get') for (const r of world.records.values()) Object.assign(r, { entry: entry('PRINT 2\n'), text: bytes('PRINT 2\n') }); };
    check('a newer text', [...(await new Tab(world).start()).asks()], [...entry('PRINT 2\n')]);
    const deleted = await left('PRINT 1\n');
    deleted.before = (what) => { if (what === 'get') deleted.records.clear(); };
    check('a deleted one', (await new Tab(deleted).start()).asks(), null);
    const held = await left('PRINT 1\n');
    held.locks.add(PLACE + ' ' + [...held.records.keys()][0]);
    check('one of an open tab', (await new Tab(held).start()).asks(), null);
  },

  // 3: what the browser refuses
  async 'without locks'() {
    for (const locks of [null, { request: () => Promise.reject(new Error('refused')) }]) {
      const world = await left('PRINT 1\n'), tab = await new Tab(world, { locks }).start();
      check('it is offered', !!tab.asks(), true);
      check('told', tab.told.join(), /does not let the page tell its tabs apart/);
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
    tab.types('PRINT 1\n');
    await tab.stored();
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
        tab.types(text);
        tab.hide();
        await tab.stored();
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
      check('told when the records cannot be read, ' + what, start.told.join(), /does not let the page keep text[^]*no room/);
      start.unsaved.none(13);
      await start.stored();
      check('they stay, ' + what, broken.texts(), ['PRINT 1\n']);
    }
  },

  // 5
  async 'the newest text is on its way when the page goes, whatever is before it'() {
    const world = new World(), tab = await new Tab(world).start();
    tab.types('PRINT 1\n');
    let open;
    world.gate = new Promise((go) => { open = go; });
    tab.hide();
    tab.types('PRINT 2\n');
    const before = world.begun;
    tab.leave();
    check('begun before the page is gone', world.begun, before + 1);
    open();
    await tab.stored();
    check('the record', world.texts(), ['PRINT 2\n']);
  },

  // 6: the answer No
  async 'No deletes nothing at once'() {
    for (const way of ['Delete', 'Close']) {
      const world = await left('PRINT 1\n'), tab = await new Tab(world).start();
      tab.unsaved.none(13);
      await tab.stored();
      check('the record', world.texts(), ['PRINT 1\n']);
      const box = tab.offers[0];
      check('the box', box?.text, /chose not to recover the unsaved program, x\.bas,/);
      tab.types('PRINT 2\n');
      tab.hide();
      await tab.stored();
      check('the records while the box is open', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
      if (way === 'Delete')
        box.buttons.Delete();
      else
        box.close();
      await tab.stored();
      check(way, world.texts(), way === 'Delete' ? ['PRINT 2\n'] : ['PRINT 1\n', 'PRINT 2\n']);
      check('the box is closed', box.open, false);
      tab.types('PRINT 3\n');
      tab.hide();
      await tab.stored();
      check(way + ' and another text', world.texts(), ['PRINT 3\n']);
    }
  },

  async 'No, and a change before the IDE says anything else'() {
    const world = await left('PRINT 1\n'), tab = await new Tab(world).start();
    tab.types('PRINT 2\n');
    tab.hide();
    await tab.stored();
    check('the box', tab.offers.length, 1);
    check('the records', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
  },

  // 7: what a record says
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
      check('the box', tab.offers.map((o) => o.text).join(), /could not be recovered in the IDE/);
      tab.offers[0].close();
      tab.types('PRINT 2\n');
      tab.hide();
      await tab.stored();
      check('it stays after Close', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
    }
  },

  // a page that the browser keeps for Back
  async 'a page that was left gives its records back'() {
    const world = new World(), first = await new Tab(world).start();
    first.types('PRINT 1\n');
    first.leave();
    await first.stored();
    await turn();
    const second = await new Tab(world).start();
    check('it is offered', !!second.asks(), true);
    await second.yes();
    first.comesBack();
    await turn();
    await turn();
    await first.stored();
    check('each has its own then', world.records.size, 2);
    second.use();
    second.types('PRINT 2\n');
    second.hide();
    await second.stored();
    check('the texts', world.texts(), ['PRINT 1\n', 'PRINT 2\n']);
  },
};

const error = console.error;
console.error = () => {};
for (name of Object.keys(tests))
  try {
    await tests[name]();
  } catch (e) {
    check('no exception', e.stack, '');
  }
console.error = error;
console.log(`web-ide-unsaved-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
