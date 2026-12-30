// Tabs with the write-back of the kept files (runtime/backends/browser/browser.js, docs/adr/1067-*.md) and stand-ins for
// Emscripten's file system and IndexedDB, for browser-files-test.mjs and web-ide-unsaved-test.mjs.
//
//   const store = new Store();              // the database that all tabs have
//   const tab = new Tab(store, older);      // a page that has loaded it; older: one made before #900
//   tab.write('x.bas', text); await tab.stored(); store.files();
import { readFileSync } from 'node:fs';
import { posix } from 'node:path';

export const HOME = '/home/web_user';
let lib;
new Function('addToLibrary', readFileSync(new URL('../runtime/backends/browser/browser.js', import.meta.url), 'utf8'))((o) => { lib = o; });
// the functions of the store, each as the linker puts it in the page
const PARTS = ['Transaction', 'Request', 'Times', 'About', 'Store', 'WriteBack'].map((n) => 'qbrtWeb' + n);
const make = () => new Function('qbrtWeb', 'FS', 'IDBFS', 'PATH', 'console', 'setTimeout',
  PARTS.map((n) => `const ${n} = ${lib['$' + n]};`).join('\n') + `\nreturn { ${PARTS.join(', ')} };`);
const load = make();
// $qbrtWebStore as it was in the pages before #900, which can still be open
lib.$qbrtWebStore = async (st) => {
  var files = [];
  await qbrtWebTransaction(st.db, 'readwrite', async (store) => {
    var times = await qbrtWebTimes(store);
    // from here to the last request nothing else runs: this is the moment
    st.again = false;
    var asked = [];
    for (var r of st.roots)
      IDBFS.getLocalSet(r.mount, (err, set) => {
        for (var [p, { timestamp }] of set.entries) {
          var node = FS.lookupPath(p).node;
          files.push([node, p]);
          // changed, or another file than the one stored under this name,
          // which can have the same time
          if (times.get(p) !== timestamp.getTime() || node.qbrtStored !== p)
            IDBFS.loadLocalEntry(p, (err, entry) => {
              if (err)
                throw err;
              asked.push(store.put(entry, p));
            });
          times.delete(p);
        }
      });
    for (var p of times.keys())
      if (st.dirs.some((d) => p.startsWith(d + '/')))
        asked.push(store.delete(p));
    await Promise.all(asked.map(qbrtWebRequest));
  });
  for (var [node, p] of files)
    node.qbrtStored = p;
};
const loadOlder = make();

export const bytes = (text) => new TextEncoder().encode(text), string = (data) => new TextDecoder().decode(data);
export const turn = () => new Promise((next) => setImmediate(next));
export const byPath = ([p], [q]) => (p < q ? -1 : 1);

// The database, which all tabs have: transactions one after the other, and in each its requests in their order
export class Store {
  records = new Map();
  queue = [];
  now = 1000;
  refuse = () => false;      // (what, path): whether a request fails
  changed = () => {};        // (tab, records before, records after), when a transaction is done

  transaction(tab) {
    const store = this, tx = { jobs: [], tab, after: null };
    const ask = (what, path, fn) => {
      const request = {};
      tx.jobs.push(() => {
        if (store.refuse(what, path)) {
          tx.failed = tx.error = new Error('no room');
          return;
        }
        request.result = fn();
        request.onsuccess?.();
      });
      return request;
    };
    const work = {
      get: (p) => ask('get', p, () => structuredClone(tx.after.get(p))),
      put: (value, p) => { const now = structuredClone(value); return ask('put', p, () => { tx.after.set(p, now); }); },
      delete: (p) => ask('delete', p, () => { tx.after.delete(p); }),
      index: () => ({ openKeyCursor() {
        const request = {};
        let list = null, i = 0;
        const next = () => tx.jobs.push(() => {
          list ??= [...tx.after].filter(([, v]) => v.timestamp);
          request.result = i < list.length ? { primaryKey: list[i][0], key: list[i][1].timestamp, continue: () => { i++; next(); } } : null;
          request.onsuccess();
        });
        next();
        return request;
      } }),
    };
    this.queue.push(tx);
    return Object.assign(tx, { objectStore: () => work, abort: () => { tx.failed ??= new Error('aborted'); } });
  }

  // one request, or the end of a transaction
  async step() {
    const tx = this.queue[0];
    if (!tx)
      return;
    tx.after ??= new Map(this.records);
    if (!tx.failed && !tx.tab.gone && tx.jobs.length)
      tx.jobs.shift()();
    else {
      this.queue.shift();
      if (tx.failed || tx.tab.gone)
        tx.onabort();
      else {
        const before = this.records;
        this.records = tx.after;
        this.changed(tx.tab, before, tx.after);
        tx.oncomplete();
      }
    }
    await turn();
  }

  files() {
    return Object.fromEntries([...this.records].filter(([p]) => p[0] === '/').sort(byPath).map(([p, e]) => [p.slice(HOME.length + 1), e.contents ? string(e.contents) : 'folder']));
  }
}

// A tab: the files that it has loaded, and those that its program changes
export class Tab {
  said = [];
  told = 0;                  // how often of a tab with an older page
  gone = false;

  // older: with a page made before #900
  constructor(store, older) {
    const tab = this, nodes = tab.nodes = new Map();
    tab.store = store;
    tab.older = older;
    const st = tab.storage = { state: 'persistent', dirs: [HOME], roots: [{ mount: {} }], error: '', busy: false, again: false, copies: [], older: false, page: 'page' + ++store.now, count: 0, known: new Map(), lines: new Map(),
      db: { transaction: () => store.transaction(tab) } };
    tab.web = { storage: st, otherTabs: (copies, old) => { tab.told += old; } };
    const FS = { lookupPath: (p) => ({ node: nodes.get(p) }) };
    const IDBFS = {
      getLocalSet: (mount, done) => done(null, { entries: new Map([...nodes].map(([p, n]) => [p, { timestamp: new Date(n.time) }])) }),
      loadLocalEntry: (p, done) => { const n = nodes.get(p); done(null, n.data ? { timestamp: new Date(n.time), mode: 33206, contents: n.data } : { timestamp: new Date(n.time), mode: 16877 }); },
    };
    tab.page = (older ? loadOlder : load)(tab.web, FS, IDBFS, { basename: posix.basename, dirname: posix.dirname }, { error() {}, warn: (text) => tab.said.push(text) }, (fn) => setImmediate(() => tab.gone || fn()));
    // as $qbrtWebStorage fills the folders
    for (const [p, e] of [...store.records].filter(([path]) => path[0] === '/').sort(byPath)) {
      if (posix.dirname(p) !== HOME && nodes.get(posix.dirname(p))?.data !== null)
        throw new Error('a stored file is in no folder: ' + p);
      const time = e.timestamp.getTime();
      nodes.set(p, { time, data: e.contents ? e.contents.slice() : null, qbrtStored: p });
      st.known.set(p, { time, mark: tab.page.qbrtWebAbout(store.records.get('versions:'), p, time).mark, folder: !e.contents });
    }
  }

  #touch(p) {
    const up = this.nodes.get(posix.dirname(p));
    if (up)
      up.time = ++this.store.now;
  }

  // what a program does, with no write-back yet; false when it cannot
  write(file, text) {
    const p = HOME + '/' + file, node = this.nodes.get(p), up = posix.dirname(p);
    if (node ? !node.data : up !== HOME && this.nodes.get(up)?.data !== null)
      return false;
    if (!node)
      this.#touch(p);
    this.nodes.set(p, Object.assign(node ?? {}, { time: ++this.store.now, data: bytes(text) }));
    return true;
  }

  folder(file) {
    const p = HOME + '/' + file;
    if (this.nodes.has(p) || posix.dirname(p) !== HOME)
      return false;
    this.nodes.set(p, { time: ++this.store.now, data: null });
    return true;
  }

  remove(file) {
    const p = HOME + '/' + file;
    if (!this.nodes.has(p) || [...this.nodes.keys()].some((q) => q.startsWith(p + '/')))
      return false;
    this.nodes.delete(p);
    this.#touch(p);
    return true;
  }

  // NAME: a file keeps its time
  move(from, to) {
    const [p, q] = [from, to].map((f) => HOME + '/' + f), node = this.nodes.get(p), old = this.nodes.get(q), up = posix.dirname(q);
    if (!node?.data || p === q || old && !old.data || up !== HOME && this.nodes.get(up)?.data !== null)
      return false;
    this.nodes.delete(p);
    this.nodes.set(q, node);
    this.#touch(p);
    this.#touch(q);
    return true;
  }

  asks() {
    this.page.qbrtWebWriteBack();
  }

  async stored() {
    this.asks();
    for (let i = 0; this.storage.busy && i < 5000; i++)
      await (this.store.queue.length ? this.store.step() : turn());
    if (this.storage.busy)
      throw new Error('the write-back does not end');
  }

  async save(file, text) {
    this.write(file, text);
    await this.stored();
  }

  files() {
    return Object.fromEntries([...this.nodes].sort(byPath).map(([p, n]) => [p.slice(HOME.length + 1), n.data ? string(n.data) : 'folder']));
  }
}

export async function open(files, tabs) {
  const store = new Store(), first = new Tab(store);
  for (const [p, text] of Object.entries(files))
    text === 'folder' ? first.folder(p) : first.write(p, text);
  await first.stored();
  return [store, ...Array.from({ length: tabs }, () => new Tab(store))];
}
