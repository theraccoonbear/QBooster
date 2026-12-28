// The kept directories when something goes wrong (scripts/web-test.mjs --check keep;
// docs/adr/1067-*.md): runtime/tests/browser/keep_store.bas is loaded with "make",
// "move" and "look", with a fault put into some loads. Its expected output is
// qb64pe's for the runs make, look, move, look, each under a "--- run N" line.
//
//   same     no fault, but every file is made in the same millisecond: moved files
//            have the times of the stored ones they replace. Each load prints its run.
//   idle     a load that changes nothing stores and removes nothing in IndexedDB, and
//            after one new file no other file is stored again; the files of a folder
//            that this page does not keep stay stored
//   fill     the database cannot be opened, or an old one of the program's folder:
//            nothing is kept in that load, the error is reported, and the next load
//            finds every file
//   refused  the store of a file is refused while files are moved: all that was stored
//            stays as it was, and the error is reported; when the store works again,
//            the next change stores everything
//   closed   the page is closed after the first transaction of the moves
//   import   files that an earlier version of the page stored in a database for each
//            folder are found, with the copy refused, with the removal of the old ones
//            refused, and with no fault
//
// scripts/web-test-ops.mjs checks the rule of ADR-1067 for other orders of operations.
import { isDeepStrictEqual } from 'node:util';
import { sleep, until } from './web-cdp.mjs';

const START = '/home/web_user', PROG = '/app';
// the texts that "make" saves and "move" keeps
const TEXTS = ['bbbbbbbb', 'old log', 'new over', 'in dir', 'new in', 'alone', 'was file', 'chained', 'back', 'swap 1', 'swap 2'];

// Runs in the page before its own scripts: every change in IndexedDB goes to
// qbKeep.log and what is stored after each transaction of "move" to
// qbKeep.states, and a load with ?fault= gets that fault.
export const keepHook = (kind) => `(() => {
  const params = new URLSearchParams(location.search), part = params.get('args'), fault = params.get('fault');
  const prefix = 'qbooster:' + new URL('.', location.href).pathname + ':', dir = (db) => db.name.slice(prefix.length);
  const wait = (r) => new Promise((res, rej) => { r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
  const q = window.qbKeep = { log: [], states: [], refuse: fault === 'refused' };
  const open = IDBFactory.prototype.open, transaction = IDBDatabase.prototype.transaction;
  const { put, delete: remove, clear } = IDBObjectStore.prototype;
  // every stored path, with a file's length and the start of its text
  const read = async (db) => {
    const store = transaction.call(db, 'FILE_DATA').objectStore('FILE_DATA');
    const [keys, values] = await Promise.all([wait(store.getAllKeys()), wait(store.getAll())]);
    return Object.fromEntries(keys.map((k, i) => [k, values[i].contents ?
      values[i].contents.length + ' ' + new TextDecoder().decode(values[i].contents.slice(0, 8)) : 'folder']));
  };
  // what a database holds: the common one, or the old one of a folder
  q.stored = async (name = 'files') => {
    const db = await wait(open.call(indexedDB, prefix + name));
    const all = await read(db);
    db.close();
    return all;
  };
  // puts files into the old database of a folder, made as Emscripten makes it: all
  // files of the folder in the common one, which is emptied, or those given
  q.old = async (name, files) => {
    const common = await wait(open.call(indexedDB, prefix + 'files'));
    const from = transaction.call(common, 'FILE_DATA', 'readwrite').objectStore('FILE_DATA');
    if (!files) {
      const [keys, values] = await Promise.all([wait(from.getAllKeys()), wait(from.getAll())]);
      files = keys.map((k, i) => [k, values[i]]).filter(([k]) => k.startsWith(name + '/'));
      await Promise.all(files.map(([k]) => wait(remove.call(from, k))));
    }
    common.close();
    const r = open.call(indexedDB, prefix + name, 21);
    r.onupgradeneeded = () => r.result.createObjectStore('FILE_DATA').createIndex('timestamp', 'timestamp', { unique: false });
    const db = await wait(r), store = transaction.call(db, 'FILE_DATA', 'readwrite').objectStore('FILE_DATA');
    await Promise.all(files.map(([k, v]) => wait(put.call(store, v, k))));
    db.close();
  };
  // files of a text and an age in seconds, or folders
  q.put = async (name, files) => {
    const entries = files.map(([k, t, age]) => [k, t === null ? { timestamp: new Date(), mode: 16877 } :
      { timestamp: new Date(Date.now() - 1000 * age), mode: 33206, contents: new TextEncoder().encode(t) }]);
    if (name !== 'files')
      return q.old(name, entries);
    const db = await wait(open.call(indexedDB, prefix + name)), store = transaction.call(db, 'FILE_DATA', 'readwrite').objectStore('FILE_DATA');
    await Promise.all(entries.map(([k, v]) => wait(put.call(store, v, k))));
    db.close();
  };
  for (const op of ['put', 'delete', 'clear']) {
    const f = { put, delete: remove, clear }[op];
    IDBObjectStore.prototype[op] = function (...a) {
      const tx = this.transaction, name = dir(tx.db);
      if (op === 'put' && q.refuse || fault === 'copy' && name === 'files' || fault === 'left' && name !== 'files') {
        Promise.resolve().then(() => { try { tx.abort(); } catch { /* aborted already */ } });
        throw new DOMException('injected', 'QuotaExceededError');
      }
      q.log.push(op + ' ' + (op === 'put' ? a[1] : a[0]));
      return f.apply(this, a);
    };
  }
  IDBDatabase.prototype.transaction = function (stores, mode) {
    const tx = transaction.apply(this, arguments);
    if (mode === 'readwrite')
      tx.addEventListener('complete', () => {
        if (part === 'move')
          q.states.push(read(this));
        if (fault === 'closed')
          window.qbKeepClose('');
      });
    return tx;
  };
  IDBFactory.prototype.open = function (name) {
    if (!(fault === 'open' && name === prefix + 'files' || fault === 'open-old' && name === prefix + '${PROG}'))
      return open.apply(this, arguments);
    const r = {};
    setTimeout(() => r.onerror({ target: { error: new DOMException('injected', 'UnknownError') } }), 0);
    return r;
  };
  if ('${kind}' === 'same') {
    // the first load at one time, the later ones at one after it
    const time = +(sessionStorage.qbKeepTime ||= Date.now()) + (part === 'make' ? 0 : 5000);
    Date.now = () => time;
  }
})()`;

// b the browser, page its first page, on which "make" has been started;
// t: { kind, runs, url(args), begin, ended, say, fail }
export async function keepFaults(b, page, t) {
  const { kind, runs } = t;
  let failed = false;
  const fail = (s) => { failed = true; t.fail(s); };
  const say = (s) => failed || t.say(s);
  const settle = async () => {
    await until('the files to be written back', () => page.eval('Module.qbrtStorageIdle()'), 30000);
    // a write-back that should not come is given time to show itself
    await sleep(300);
  };
  const same = (label, got, want) => {
    if (got !== want) {
      fail(`${label} printed other than qb64pe's`);
      console.log('--- page\n' + got + '--- qb64pe\n' + want + '---');
    }
  };
  const load = async (args, label, state = 'persistent') => {
    await page.send('Page.navigate', { url: t.url(args) });
    await t.begin(page);
    const p = await t.ended(page);
    if (p.storage?.state !== state)
      fail(`${label}: storage ${JSON.stringify(p.storage)}, not ${state}`);
    if (p.exitCode !== 0 || p.errors)
      fail(`${label}: exit status ${p.exitCode}, stderr ${p.errors}`);
    await settle();
    return p;
  };
  const stored = (name = 'files') => page.eval(`qbKeep.stored('${name}')`);
  // what is wrong with a state of the database
  const lost = (state) => {
    const texts = Object.values(state).map((v) => v.replace(/^\d+ /, ''));
    const wrong = TEXTS.filter((s) => !texts.includes(s)).map((s) => `'${s}' is under no name`);
    for (const path in state) {
      const up = path.replace(/\/[^/]*$/, '');
      if (up !== START && up !== PROG && state[up] !== 'folder')
        wrong.push(`${path} is stored and ${up} is no folder`);
    }
    return wrong;
  };
  const checkStates = async () => {
    const states = await page.eval('Promise.all(qbKeep.states)');
    if (!states.length)
      fail('no transaction was seen');
    states.forEach((state, i) => {
      const wrong = lost(state);
      if (wrong.length)
        fail(`after transaction ${i + 1} of ${states.length}: ${wrong.join('; ')}`);
    });
    return states.length;
  };
  const changes = () => page.eval('qbKeep.log');
  const errors = [];
  page.on((m) => {
    if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error')
      errors.push(m.params.args.map((a) => a.value ?? a.description).join(' '));
  });
  // the fault is in the state and once on the console
  const reported = async (label) => {
    const error = await page.eval('Module.qbrtState().storage.error');
    if (!error.includes('injected'))
      fail(`${label}: the fault is not in qbrtState().storage.error: '${error}'`);
    const n = errors.splice(0).filter((e) => e.includes('injected')).length;
    if (n !== 1)
      fail(`${label}: the fault is on the console ${n} times`);
  };

  same('make', (await t.ended(page)).output, runs[0]);
  await settle();
  const made = await stored();

  if (kind === 'same') {
    same('look after make', (await load('look', 'the second load')).output, runs[1]);
    same('move', (await load('move', 'the third load')).output, runs[2]);
    const n = await checkStates();
    same('look after move', (await load('look', 'the fourth load')).output, runs[3]);
    say(`moved files with the times of the stored ones are kept, in ${n} transactions`);
  } else if (kind === 'idle') {
    // as a build that kept another folder left it
    await page.eval(`qbKeep.put('files', [['/other', null], ['/other/saved.txt', 'other', 10]]).then(() => 1)`);
    same('look', (await load('look', 'the second load')).output, runs[1]);
    const log = await changes();
    if (log.length)
      fail(`a load that changes nothing made ${log.length} changes in IndexedDB: ${log.slice(0, 5).join(', ')}`);
    if (await page.eval("Module.qbrtFS.analyzePath('/other').exists"))
      fail('files of a folder that is not kept were filled in');
    const names = await page.eval('indexedDB.databases().then((l) => l.map((d) => d.name))');
    if (names.length !== 1)
      fail(`one database is enough: ${JSON.stringify(names)}`);
    // one new file: the others are not stored again
    await page.eval(`(Module.qbrtFS.writeFile('${PROG}/any.txt', new Uint8Array(1)), 1)`);
    await settle();
    const more = await changes();
    if (!more.includes(`put ${PROG}/any.txt`) || more.some((l) => l.startsWith('delete') || /\.(dat|txt)$/.test(l) && !l.endsWith('/any.txt')))
      fail(`one new file made these changes in IndexedDB: ${more.join(', ')}`);
    if ((await stored())['/other/saved.txt'] !== '5 other')
      fail('a file of a folder that is not kept is no longer stored');
    say('a load that changes nothing stores nothing, and a new file only itself');
  } else if (kind === 'fill') {
    for (const fault of ['open', 'open-old']) {
      await load('look&fault=' + fault, `the load with the fault ${fault}`, 'unavailable');
      await reported(fault);
      const log = await changes();
      if (log.length)
        fail(`the load with the fault ${fault} changed IndexedDB: ${log.slice(0, 5).join(', ')}`);
      if (await page.eval(`Module.qbrtFS.analyzePath('${START}/in1.txt').exists`))
        fail(`the start folder was filled with the fault ${fault}`);
      same('look after the failure', (await load('look', 'the load after it')).output, runs[1]);
    }
    say('a database that cannot be opened costs no stored file, and is reported');
  } else if (kind === 'refused') {
    const p = await load('move&fault=refused', 'the load with a refused store');
    same('move', p.output, runs[2]);
    await reported('a refused store');
    const now = await stored();
    if (!isDeepStrictEqual(now, made))
      fail(`the refused store changed what is stored: ${JSON.stringify(now)}, was ${JSON.stringify(made)}`);
    // the store works again: any change stores what was left
    await page.eval(`(qbKeep.refuse = false, Module.qbrtFS.writeFile('${PROG}/any.txt', new Uint8Array(1)), 1)`);
    await settle();
    await checkStates();
    const left = await page.eval('Module.qbrtState().storage.error');
    if (left)
      fail(`qbrtState().storage.error is still '${left}'`);
    same('look after move', (await load('look', 'the last load')).output, runs[3]);
    say('a refused store leaves everything stored as it was, and is reported');
  } else if (kind === 'closed') {
    const other = await b.page('about:blank', keepHook(kind));
    await other.send('Runtime.addBinding', { name: 'qbKeepClose' });
    const closed = new Promise((res) => other.on((m) => {
      if (m.method === 'Runtime.bindingCalled') {
        other.send('Page.close').catch(() => {});
        res(true);
      }
    }));
    await other.send('Page.navigate', { url: t.url('move&fault=closed') });
    await t.begin(other);
    if (!await Promise.race([closed, sleep(30000).then(() => false)]))
      throw new Error('the moved files were not stored');
    await sleep(500);
    await load('look', 'the load after the page was closed');
    const wrong = lost(await stored());
    if (wrong.length)
      fail(`after the page was closed: ${wrong.join('; ')}`);
    say('a page closed in the middle of a move leaves every file stored');
  } else if (kind === 'import') {
    // as an earlier version of the page left them
    await page.eval(`qbKeep.old('${PROG}').then(() => qbKeep.old('${START}')).then(() => 1)`);
    const old = { [PROG]: await stored(PROG), [START]: await stored(START) };
    if (Object.keys(await stored()).length || !isDeepStrictEqual({ ...old[PROG], ...old[START] }, made))
      throw new Error('the old databases were not made');
    for (const fault of ['copy', 'left']) {
      await load('look&fault=' + fault, `the load with the fault ${fault}`, 'unavailable');
      await reported(fault);
      for (const d in old)
        if (!isDeepStrictEqual(await stored(d), old[d]))
          fail(`the fault ${fault} changed the old database of ${d}`);
    }
    // files of one name in both: the later one is kept, and what cannot be put beside the others stays where it is
    await page.eval(`qbKeep.put('files', [['${PROG}/late.txt', 'early', 20], ['${PROG}/early.txt', 'late', 10],
      ['${PROG}/one', null], ['${PROG}/one/x', 'in one', 10], ['${PROG}/two', 'two', 10]])
      .then(() => qbKeep.put('${PROG}', [['${PROG}/late.txt', 'late', 10], ['${PROG}/early.txt', 'early', 20],
      ['${PROG}/one', 'one', 0], ['${PROG}/two', null], ['${PROG}/two/y', null], ['${PROG}/two/y/z', 'in two', 0]])).then(() => 1)`);
    same('look', (await load('look', 'the load that finds the old files')).output, runs[1]);
    const all = { ...made, [PROG + '/late.txt']: '4 late', [PROG + '/early.txt']: '4 late', [PROG + '/one']: 'folder', [PROG + '/one/x']: '6 in one', [PROG + '/two']: '3 two' };
    const now = await stored();
    if (!isDeepStrictEqual({ ...now }, Object.fromEntries(Object.entries(all).sort(([p], [q]) => (p < q ? -1 : 1)))))
      fail(`the old files were stored as ${JSON.stringify(now)}, not ${JSON.stringify(all)}`);
    const left = { ...await stored(PROG), ...await stored(START) };
    if (!isDeepStrictEqual(left, { [PROG + '/one']: '3 one', [PROG + '/two']: 'folder', [PROG + '/two/y']: 'folder', [PROG + '/two/y/z']: '6 in two' }))
      fail(`the old databases hold ${JSON.stringify(left)}`);
    same('look again', (await load('look', 'the load after it')).output, runs[1]);
    const log = await changes();
    if (log.length)
      fail(`the load after it changed IndexedDB: ${log.slice(0, 5).join(', ')}`);
    say('files in the databases of an earlier version are found, and none is lost by a fault');
  } else {
    throw new Error('no kind ' + kind);
  }
}
