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
const PARTS = ['Transaction', 'Request', 'Times', 'Version', 'Store', 'WriteBack'].map((n) => 'qbrtWeb' + n);
const load = new Function('qbrtWeb', 'FS', 'IDBFS', 'PATH', 'console', 'setTimeout',
  PARTS.map((n) => `const ${n} = ${lib['$' + n]};`).join('\n') + `\nreturn { ${PARTS.join(', ')} };`);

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
  gone = false;

  constructor(store) {
    const tab = this, nodes = tab.nodes = new Map();
    tab.store = store;
    const st = tab.storage = { state: 'persistent', dirs: [HOME], roots: [{ mount: {} }], error: '', busy: false, again: false, copies: [], page: 'page' + ++store.now, count: 0, known: new Map(),
      db: { transaction: () => store.transaction(tab) } };
    tab.web = { storage: st };
    const FS = { lookupPath: (p) => ({ node: nodes.get(p) }) };
    const IDBFS = {
      getLocalSet: (mount, done) => done(null, { entries: new Map([...nodes].map(([p, n]) => [p, { timestamp: new Date(n.time) }])) }),
      loadLocalEntry: (p, done) => { const n = nodes.get(p); done(null, n.data ? { timestamp: new Date(n.time), mode: 33206, contents: n.data } : { timestamp: new Date(n.time), mode: 16877 }); },
    };
    tab.page = load(tab.web, FS, IDBFS, { basename: posix.basename, dirname: posix.dirname }, { error() {}, warn: (text) => tab.said.push(text) }, (fn) => setImmediate(() => tab.gone || fn()));
    // as $qbrtWebStorage fills the folders
    for (const [p, e] of [...store.records].filter(([path]) => path[0] === '/').sort(byPath)) {
      if (posix.dirname(p) !== HOME && nodes.get(posix.dirname(p))?.data !== null)
        throw new Error('a stored file is in no folder: ' + p);
      const time = e.timestamp.getTime();
      nodes.set(p, { time, data: e.contents ? e.contents.slice() : null, qbrtStored: p });
      st.known.set(p, { time, version: tab.page.qbrtWebVersion(store.records.get('versions:'), p, time), line: '', folder: !e.contents });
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
  async 'a copy is not replaced by another line of versions'() {
    const [store, a, b] = await open({ 'x.bas': 'old' }, 2);
    await a.save('x.bas', 'a1');
    await b.save('x.bas', 'b1');
    // a has a new file with that name
    a.move('x.bas', 'moved.bas');
    a.write('x.bas', 'another');
    await a.stored();
    await b.save('x.bas', 'b2');
    check('the store', store.files(), { 'moved.bas': 'a1', 'x-copy1.bas': 'a1', 'x-copy2.bas': 'another', 'x.bas': 'b2' });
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
// deleted; author: the tab that wrote a text
async function order(seed, say) {
  let state = seed;
  const random = (n) => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) % n;
  };
  const one = (list) => list[random(list.length)];
  const store = new Store(), most = 1 + random(3), author = new Map(), wrong = (rule, t) => { throw new Error(`${rule}: ${t}`); };
  const names = ['a.b', 'a.b', 'a.b', 'c', 'c', 'd', 'd/a.b', 'd/c', 'a-copy1.b', 'c-copy1'];
  let tabs = [], count = 0;

  store.changed = (tab, before, after) => {
    const texts = (records) => new Set([...records].filter(([p, e]) => p[0] === '/' && e.contents).map(([, e]) => string(e.contents)));
    const now = texts(after);
    for (const t of texts(before))
      // the page that writes had it and gave it up, or whoever wrote it did, and the store has a later state of that
      if (!now.has(t) && !tab.gave.has(t) && !author.get(t).gave.has(t))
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
    const tab = Object.assign(new Tab(store), { gave: new Set() });
    tabs.push(tab);
  };
  // when all have stored, each text that a page wrote and still has is in the store, unless a page that had it gave it up
  const quiet = async () => {
    store.refuse = () => false;
    const open = tabs.filter((tab) => !tab.gone);
    for (const tab of open)
      await tab.stored();
    const texts = Object.values(store.files());
    for (const tab of open) {
      check('no error', tab.storage.error, '');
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
