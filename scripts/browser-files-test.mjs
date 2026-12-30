// The write-back of the kept files (runtime/backends/browser/browser.js, docs/adr/1067-*.md) with stand-ins for
// Emscripten's file system and IndexedDB: single cases with several tabs, then the ADR's rules in random orders of
// events, the same in each run. With real tabs: scripts/web-test-keep.mjs, --kind tabs.
//
// usage: node scripts/browser-files-test.mjs [SEED]
//   SEED  only this one of the random orders, with its steps
// Run by scripts/browser-files-test.sh; exits 1 when a check fails.
import { readFileSync } from 'node:fs';
import { posix } from 'node:path';

const HOME = '/home/web_user';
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

let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  if (JSON.stringify(got) !== JSON.stringify(want)) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
}

const bytes = (text) => new TextEncoder().encode(text), string = (data) => new TextDecoder().decode(data);
const turn = () => new Promise((next) => setImmediate(next));
const byPath = ([p], [q]) => (p < q ? -1 : 1);

// The database, which all tabs have: transactions one after the other, and in each its requests in their order
class Store {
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
class Tab {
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
    check('the write-back ends', this.storage.busy, false);
  }

  async save(file, text) {
    this.write(file, text);
    await this.stored();
  }

  files() {
    return Object.fromEntries([...this.nodes].sort(byPath).map(([p, n]) => [p.slice(HOME.length + 1), n.data ? string(n.data) : 'folder']));
  }
}

async function open(files, tabs) {
  const store = new Store(), first = new Tab(store);
  for (const [p, text] of Object.entries(files))
    text === 'folder' ? first.folder(p) : first.write(p, text);
  await first.stored();
  return [store, ...Array.from({ length: tabs }, () => new Tab(store))];
}

const tests = {
  async 'each tab saves a file of its own'() {
    for (const order of [[1, 2], [2, 1]]) {
      const all = await open({ 'old.bas': 'old' }, 2), store = all[0];
      await all[order[0]].save('x.bas', 'x');
      await all[order[1]].save('y.bas', 'y');
      check('the store', store.files(), { 'old.bas': 'old', 'x.bas': 'x', 'y.bas': 'y' });
    }
  },
  async 'a file changed or deleted in one tab stays so when the other saves another'() {
    const [store, a, b] = await open({ 'x.bas': 'old', 'z.bas': 'z' }, 2);
    await a.save('x.bas', 'new');
    a.remove('z.bas');
    await a.stored();
    await b.save('y.bas', 'y');
    check('the store', store.files(), { 'x.bas': 'new', 'y.bas': 'y' });
  },
  async 'a file that both have changed'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    await a.save('x.bas', 'from a');
    await b.save('x.bas', 'from b');
    check('the store', store.files(), { 'x-copy1.bas': 'from a', 'x.bas': 'from b' });
    check('said', b.said.join(), HOME + '/x.bas was changed in another tab too: that version is now ' + HOME + '/x-copy1.bas');
    check('for the page', b.storage.copies, [{ file: HOME + '/x.bas', copy: HOME + '/x-copy1.bas' }]);
    // in turns there is one copy, of the other's last version
    for (const n of [1, 2, 3]) {
      await a.save('x.bas', 'a' + n);
      check('the store after a, ' + n, store.files(), { 'x-copy1.bas': n === 1 ? 'from b' : 'b' + (n - 1), 'x.bas': 'a' + n });
      await b.save('x.bas', 'b' + n);
      check('the store after b, ' + n, store.files(), { 'x-copy1.bas': 'a' + n, 'x.bas': 'b' + n });
    }
  },
  async 'a new file of one name in both, and one with the same text'() {
    const [store, a, b] = await open({}, 2);
    await a.save('x', 'from a');
    await b.save('x', 'from b');
    await a.save('.rc', 'same');
    await b.save('.rc', 'same');
    check('the store', store.files(), { '.rc': 'same', x: 'from b', 'x-copy1': 'from a' });
  },
  async 'both save at the same moment'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    a.write('x.bas', 'from a');
    b.write('x.bas', 'from b');
    a.asks();
    b.asks();
    await a.stored();
    await b.stored();
    check('the store', store.files(), { 'x-copy1.bas': 'from a', 'x.bas': 'from b' });
  },
  async 'three tabs in turns'() {
    const [store, ...tabs] = await open({ 'x.bas': 'old' }, 3);
    for (const n of [1, 2, 3])
      for (const [i, tab] of tabs.entries())
        await tab.save('x.bas', 'tab ' + i + ' ' + n);
    check('the store', store.files(), { 'x-copy1.bas': 'tab 0 3', 'x-copy2.bas': 'tab 1 3', 'x.bas': 'tab 2 3' });
  },
  async 'a copy that someone has changed, and a file of the person with such a name, stay'() {
    const [store, a, b] = await open({ 'x.bas': 'old', 'x-copy1.bas': 'my own' }, 2);
    await a.save('x.bas', 'a1');
    await b.save('x.bas', 'b1');
    check('beside a file of that name', store.files(), { 'x-copy1.bas': 'my own', 'x-copy2.bas': 'a1', 'x.bas': 'b1' });
    const c = new Tab(store);
    await c.save('x-copy2.bas', 'worked on');
    await a.save('x.bas', 'a2');
    await b.save('x.bas', 'b2');
    check('a changed copy', store.files(), { 'x-copy1.bas': 'my own', 'x-copy2.bas': 'worked on', 'x-copy3.bas': 'a2', 'x.bas': 'b2' });
    // a file that another tab has not stored yet
    const [other, d, e] = await open({ 'x.bas': 'old' }, 2);
    await d.save('x.bas', 'd');
    e.write('x-copy1.bas', 'also mine');
    await e.save('x.bas', 'e');
    check('a name that this tab has', other.files(), { 'x-copy1.bas': 'also mine', 'x-copy2.bas': 'd', 'x.bas': 'e' });
  },
  async 'turns, in every way to replace a file'() {
    const ways = {
      'one open': (tab, text) => tab.save('x.bas', text),
      async 'KILL and a new file'(tab, text) {
        tab.remove('x.bas');
        await tab.stored();
        await tab.save('x.bas', text);
      },
      async 'KILL and a new file at once'(tab, text) {
        tab.remove('x.bas');
        await tab.save('x.bas', text);
      },
      async 'another file and NAME'(tab, text) {
        await tab.save('x.tmp', text);
        tab.remove('x.bas');
        tab.move('x.tmp', 'x.bas');
        await tab.stored();
      },
      async 'another file, KILL and NAME, all stored'(tab, text) {
        await tab.save('x.tmp', text);
        tab.remove('x.bas');
        await tab.stored();
        tab.move('x.tmp', 'x.bas');
        await tab.stored();
      },
    };
    for (const [one, first] of Object.entries(ways))
      for (const [two, second] of Object.entries(ways)) {
        const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
        for (let n = 1; n <= 50; n++) {
          await first(a, 'a' + n);
          await second(b, 'b' + n);
        }
        check(`${one} / ${two}`, store.files(), { 'x-copy1.bas': 'a50', 'x.bas': 'b50' });
      }
  },
  async 'turns with the file before kept under another name'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    for (let n = 1; n <= 20; n++) {
      a.remove('x.bak');
      a.move('x.bas', 'x.bak');
      await a.save('x.bas', 'a' + n);
      await b.save('x.bas', 'b' + n);
    }
    check('the store', store.files(), { 'x-copy1.bas': 'a20', 'x.bak': 'a19', 'x.bas': 'b20' });
  },
  async 'a copy whose text stands nowhere else is not replaced for a new file with the name'() {
    for (const more of [false, true]) {
      const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
      await a.save('x.bas', 'a1');
      await b.save('x.bas', 'b1');
      a.move('x.bas', 'moved.bas');
      if (more)
        a.write('moved.bas', 'a2');
      a.write('x.bas', 'another');
      await a.stored();
      check('stored', store.files(), more ? { 'moved.bas': 'a2', 'x-copy1.bas': 'a1', 'x-copy2.bas': 'b1', 'x.bas': 'another' }
        : { 'moved.bas': 'a1', 'x-copy1.bas': 'b1', 'x.bas': 'another' });
      await b.save('x.bas', 'b2');
      check('and changed again', store.files(), more ? { 'moved.bas': 'a2', 'x-copy1.bas': 'a1', 'x-copy2.bas': 'another', 'x.bas': 'b2' }
        : { 'moved.bas': 'a1', 'x-copy1.bas': 'another', 'x.bas': 'b2' });
    }
  },
  async 'deleted or renamed in a tab after a tab with an older page has removed it'() {
    for (const way of ['deleted', 'renamed', 'deleted, and replaced by the older page']) {
      const store = new Store(), first = new Tab(store);
      await first.save('w.bas', 'w');
      const old = new Tab(store, true), a = new Tab(store);
      await a.save('x.bas', 'x');
      const b = new Tab(store);
      await old.save(way.includes('replaced') ? 'x.bas' : 'y.bas', 'old');
      way === 'renamed' ? b.move('x.bas', 'z.bas') : b.remove('x.bas');
      await b.stored();
      await a.save('v.bas', 'v');
      check(way, store.files(), way === 'renamed' ? { 'v.bas': 'v', 'w.bas': 'w', 'y.bas': 'old', 'z.bas': 'x' }
        : way === 'deleted' ? { 'v.bas': 'v', 'w.bas': 'w', 'y.bas': 'old' } : { 'v.bas': 'v', 'w.bas': 'w', 'x.bas': 'old' });
    }
  },
  async 'a renamed file begins a line of its own'() {
    const [store, a] = await open({}, 1);
    await a.save('one', '1');
    a.move('one', 'two');
    await a.stored();
    const b = new Tab(store), c = new Tab(store);
    await a.save('one', 'a');
    await b.save('one', 'b');
    c.move('two', 'one');
    await c.stored();
    check('the store', store.files(), { one: '1', 'one-copy1': 'a', 'one-copy2': 'b' });
  },
  async 'a line that is stored again takes its copy with it'() {
    const [store, a, b, c] = await open({ 'x.bas': 'old' }, 3);
    await a.save('x.bas', 'a1');
    await b.save('x.bas', 'b1');
    await c.save('x.bas', 'c1');
    c.remove('x.bas');
    await c.stored();
    await a.save('x.bas', 'a2');
    check('no version is there to set aside', store.files(), { 'x-copy1.bas': 'a1', 'x-copy2.bas': 'b1', 'x.bas': 'a2' });
    await b.save('x.bas', 'b2');
    check('the last of each', store.files(), { 'x-copy1.bas': 'a2', 'x.bas': 'b2' });
  },
  async 'long names'() {
    for (const [file, copy] of [['a'.repeat(255), 'a'.repeat(249) + '-copy1'], ['a.' + 'e'.repeat(253), 'a-copy1.' + 'e'.repeat(199)],
      ['a'.repeat(251) + '.bas', 'a'.repeat(245) + '-copy1.bas'], ['xx' + '\u{1F600}'.repeat(62) + '.bas', 'xx' + '\u{1F600}'.repeat(60) + '-copy1.bas'],
      ['.' + 'r'.repeat(254), '.' + 'r'.repeat(248) + '-copy1']]) {
      const [store, a, b] = await open({}, 2);
      await a.save(file, 'a');
      await b.save(file, 'b');
      check('the names', store.files(), Object.fromEntries([[copy, 'a'], [file, 'b']].sort(byPath)));
      check('their length', Object.keys(store.files()).every((name) => Buffer.byteLength(name) <= 255 && name.isWellFormed()), true);
    }
  },
  async 'a tab with an older page beside one of this'() {
    const store = new Store(), first = new Tab(store);
    first.write('w.bas', 'old w');
    first.write('z.bas', 'old z');
    await first.stored();
    const old = new Tab(store, true), tab = new Tab(store);
    await tab.save('x.bas', 'x');
    await tab.save('w.bas', 'new w');
    for (let n = 1; n <= 3; n++) {
      await old.save('y.bas', 'y' + n);
      check('the older page stores all that it has', store.files(), { 'w.bas': 'old w', 'y.bas': 'y' + n, 'z.bas': 'old z' });
      await tab.save('v.bas', 'v' + n);
      check('the next write-back puts it right', store.files(), { 'v.bas': 'v' + n, 'w-copy1.bas': 'old w', 'w.bas': 'new w', 'x.bas': 'x', 'y.bas': 'y' + n, 'z.bas': 'old z' });
      check('told once', tab.told, 1);
    }
    await old.save('w.bas', 'from the older page');
    await tab.stored();
    check('what it has changed is kept too', [store.files()['w.bas'], store.files()['w-copy1.bas']], ['new w', 'from the older page']);
    // with a third tab that stores in between
    const third = new Tab(store);
    await old.save('y.bas', 'y');
    await third.save('t.bas', 't');
    await tab.stored();
    check('after another tab has stored', Object.keys(store.files()), ['t.bas', 'v.bas', 'w-copy1.bas', 'w.bas', 'x.bas', 'y.bas', 'z.bas']);
    check('a tab that nothing was taken from', third.told, 0);
    // a newer version of another tab of this version is not replaced by the one before it
    const next = new Tab(store);
    await next.save('v.bas', 'next');
    await old.save('y.bas', 'y again');
    check('without it', store.files()['v.bas'], undefined);
    await tab.stored();
    check('the tab before does not know', store.files()['v.bas'], undefined);
    await next.stored();
    check('put right by the one that has it', [store.files()['v.bas'], next.told], ['next', 1]);
    await third.stored();
    await tab.stored();
    // a file that this page deletes, and one that another tab of this version does
    tab.remove('x.bas');
    await tab.stored();
    const fourth = new Tab(store);
    fourth.remove('v.bas');
    await fourth.stored();
    await tab.stored();
    check('what is deleted stays so', Object.keys(store.files()), ['t.bas', 'w-copy1.bas', 'w.bas', 'y.bas', 'z.bas']);
  },
  async 'deleted in one and changed in the other'() {
    const [store, a, b] = await open({ 'x.bas': 'old', 'y.bas': 'old' }, 2);
    await a.save('x.bas', 'new');
    b.remove('x.bas');
    b.remove('y.bas');
    await b.stored();
    check('the changed file stays', store.files(), { 'x.bas': 'new' });
    await a.save('y.bas', 'new');
    check('and is stored again', store.files(), { 'x.bas': 'new', 'y.bas': 'new' });
  },
  async 'folders'() {
    const [store, a, b] = await open({ d: 'folder', 'd/x': 'x' }, 2);
    await a.save('d/new', 'new');
    b.remove('d/x');
    b.remove('d');
    await b.stored();
    check('a folder with a file of the other tab', store.files(), { d: 'folder', 'd/new': 'new' });
    b.write('d', 'a file now');
    await b.stored();
    check('and a file with its name', store.files(), { d: 'a file now', 'd-copy1': 'folder', 'd-copy1/new': 'new' });
    await a.save('d/more', 'more');
    check('and a file in the folder again', store.files(), { d: 'folder', 'd-copy1': 'folder', 'd-copy1/new': 'new', 'd-copy2': 'a file now', 'd/more': 'more' });
    new Tab(store);
    const [other, c, e] = await open({ d: 'folder' }, 2);
    c.remove('d');
    await c.stored();
    await e.save('d/x', 'x');
    check('a folder that the other has removed', other.files(), { d: 'folder', 'd/x': 'x' });
  },
  async 'files of an earlier version of the page'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    // it leaves no mark, and the note stays as it was
    store.records.set(HOME + '/x.bas', { timestamp: new Date(++store.now), mode: 33206, contents: bytes('earlier 1') });
    await a.save('x.bas', 'a');
    store.records.set(HOME + '/x.bas', { timestamp: new Date(++store.now), mode: 33206, contents: bytes('earlier 2') });
    await b.save('x.bas', 'b');
    check('the store', store.files(), { 'x-copy1.bas': 'earlier 1', 'x-copy2.bas': 'earlier 2', 'x.bas': 'b' });
  },
  async 'a copy that an earlier version of the page has changed'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    await a.save('x.bas', 'a1');
    await b.save('x.bas', 'b1');
    store.records.set(HOME + '/x-copy1.bas', { timestamp: new Date(++store.now), mode: 33206, contents: bytes('worked on') });
    await a.save('x.bas', 'a2');
    check('the store', store.files(), { 'x-copy1.bas': 'worked on', 'x-copy2.bas': 'b1', 'x.bas': 'a2' });
  },
  async 'files with one time'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2), now = store.now;
    a.write('x.bas', 'from a');
    store.now = now;
    b.write('x.bas', 'from b');
    await a.stored();
    await b.stored();
    check('saved in the same millisecond', store.files(), { 'x-copy1.bas': 'from a', 'x.bas': 'from b' });
    const [other, c] = await open({}, 1);
    c.write('one', '1');
    other.now--;
    c.write('two', '2');
    await c.stored();
    c.move('two', 'one');
    await c.stored();
    check('a file moved over one of its time', other.files(), { one: '2' });
    const [third, d] = await open({}, 1);
    d.write('one', '1');
    third.now--;
    d.write('two', '2');
    await d.stored();
    const e = new Tab(third);
    d.move('two', 'one');
    await d.stored();
    await e.save('one', '3');
    check('and changed in another tab', third.files(), { one: '3', 'one-copy1': '2' });
  },
  async 'a refused store'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    await a.save('x.bas', 'a');
    for (const what of ['put', 'get']) {
      store.refuse = (asked) => asked === what;
      await b.save('x.bas', 'b');
      check(what + ' refused', [store.files(), !!b.storage.error, b.said], [{ 'x.bas': 'a' }, true, []]);
    }
    store.refuse = () => false;
    await b.save('y.bas', 'y');
    check('the next change', store.files(), { 'x-copy1.bas': 'a', 'x.bas': 'b', 'y.bas': 'y' });
  },
  async 'nothing to store'() {
    const [store, a] = await open({ 'x.bas': 'x', d: 'folder' }, 1);
    let asked = 0;
    store.refuse = (what) => { asked += what !== 'get'; return false; };
    await a.stored();
    check('requests that change something', asked, 0);
  },
};

// Random events in one to three tabs. Each text is written once. gave: the texts that a tab had and then overwrote or
// deleted; author: the tab that wrote a text. older: one of two tabs has a page made before #900, beside
// one of this version, which has all that is its own in the store after its next write-back
async function order(seed, say) {
  let state = seed;
  const random = (n) => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) % n;
  };
  const one = (list) => list[random(list.length)];
  const store = new Store(), older = seed % 4 === 0, most = older ? 2 : 1 + random(3), author = new Map(), wrong = (rule, t) => { throw new Error(`${rule}: ${t}`); };
  const names = ['a.b', 'a.b', 'a.b', 'c', 'c', 'd', 'd/a.b', 'd/c', 'a-copy1.b', 'c-copy1'];
  let tabs = [], count = 0;

  const lineOf = (records, t) => {
    const at = [...records].find(([p, e]) => p[0] === '/' && e.contents && string(e.contents) === t)[0], line = records.get('versions:')?.get(at)?.line;
    return tabs.find((tab) => line?.startsWith(tab.storage.page + ':'));
  };
  store.changed = (tab, before, after) => {
    const texts = (records) => new Set([...records].filter(([p, e]) => p[0] === '/' && e.contents).map(([, e]) => string(e.contents)));
    const now = texts(after);
    // an older page does not keep to the rule
    for (const t of older ? [] : texts(before))
      // the page that writes had it and gave it up, or whoever wrote it did, or the page whose line it was in, and
      // the store has a later state of that
      if (!now.has(t) && ![tab, author.get(t), lineOf(before, t)].some((page) => page?.gave.has(t)))
        wrong('a text is lost', t);
    for (const [p, e] of after)
      if (p[0] === '/' && posix.dirname(p) !== HOME && (!after.has(posix.dirname(p)) || after.get(posix.dirname(p)).contents))
        wrong('a file is in no folder', p);
  };

  const has = (tab, file) => { const n = tab.nodes.get(HOME + '/' + file); return n?.data && string(n.data); };
  const give = (tab, t) => t && tab.gave.add(t);
  const events = {
    write(tab) {
      const file = one(names), old = has(tab, file), t = 't' + ++count;
      author.set(t, tab);
      say(`  ${file} ${t}`);
      if (tab.write(file, t)) {
        give(tab, old);
        tab.asks();
      }
    },
    remove(tab) {
      const file = one(names), old = has(tab, file);
      say('  ' + file);
      if (tab.remove(file)) {
        give(tab, old);
        tab.asks();
      }
    },
    move(tab) {
      const from = one(names), to = one(names), old = has(tab, to);
      say(`  ${from} ${to}`);
      if (tab.move(from, to)) {
        give(tab, old);
        tab.asks();
      }
    },
    folder(tab) {
      if (tab.folder('d'))
        tab.asks();
    },
    async steps() {
      for (let i = random(12); i >= 0; i--)
        await store.step();
    },
    stored: (tab) => tab.stored(),
    fail() {
      const what = one(['put', 'delete', 'get', '', '', '', '']), after = random(4);
      let n = 0;
      store.refuse = (asked) => asked === what && n++ >= after;
    },
    end(tab) {
      tab.gone = true;
    },
  };
  const visit = () => {
    const tab = Object.assign(new Tab(store, older && !tabs.some((other) => !other.gone && other.older)), { gave: new Set() });
    tabs.push(tab);
  };
  // when all have stored, each text that a page wrote and still has is in the store, unless a page that had it gave it up
  const quiet = async () => {
    store.refuse = () => false;
    const open = tabs.filter((tab) => !tab.gone);
    for (const tab of open.sort((a, b) => !!b.older - !!a.older))
      await tab.stored();
    const texts = Object.values(store.files());
    for (const tab of open) {
      check('no error', tab.storage.error, '');
      if (tab.older)
        continue;
      for (const t of Object.values(tab.files()))
        if (author.get(t) === tab && !texts.includes(t) && !tabs.some((other) => other.gave.has(t)))
          wrong('a text of an open page is not stored', t);
    }
    if (open.length === 1 && tabs.length === 1)
      check('one tab alone is stored as it is', store.files(), open[0].files());
  };

  for (let i = 0; i < 60; i++) {
    const open = tabs.filter((tab) => !tab.gone);
    if (open.length < most && (!open.length || !random(5))) {
      say('visit ' + tabs.length);
      visit();
    } else {
      const event = one(['write', 'write', 'write', 'write', 'remove', 'move', 'move', 'folder', 'steps', 'steps', 'steps', 'stored', 'stored', 'fail', 'end', 'quiet']), tab = one(open);
      say(`${event} ${tabs.indexOf(tab)}`);
      await (event === 'quiet' ? quiet() : events[event](tab));
    }
    await turn();
    say(`    ${JSON.stringify(store.files())}`);
  }
  await quiet();
  new Tab(store);
}

const only = Number(process.argv[2]), ORDERS = Number(process.env.ORDERS) || 1500;
if (only)
  await order(only, console.log);
else {
  for (name of Object.keys(tests))
    try {
      await tests[name]();
    } catch (e) {
      check('no exception', e.stack, '');
    }
  for (let seed = 1; seed <= ORDERS && failures < 3; seed++) {
    const steps = [];
    name = 'random orders, seed ' + seed;
    try {
      await order(seed, (s) => steps.push(s));
      checks++;
    } catch (e) {
      check(`after ${steps.length} steps`, e.stack.split('\n').slice(0, 3).join(' '), '');
    }
  }
}
console.log(`browser-files-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
