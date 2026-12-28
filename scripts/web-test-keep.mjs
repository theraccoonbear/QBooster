// The kept directories when something goes wrong (scripts/web-test.mjs --check keep;
// docs/adr/1067-*.md): runtime/tests/browser/keep_store.bas is loaded with "make",
// "move" and "look", with a fault put into some loads. Its expected output is
// qb64pe's for the runs make, look, move, look, each under a "--- run N" line.
//
//   same     no fault, but every file is made in the same millisecond: moved files
//            have the times of the stored ones they replace. Each load prints its run.
//   idle     a load that changes nothing stores and removes nothing in IndexedDB, and
//            after one new file no other file is stored again
//   fill     the program's folder fails to open, before and after the start folder
//            is filled: nothing is kept in that load, and the next one finds every file
//   refused  the start folder's store is refused while files are moved there: the
//            old names stay stored, the other changes are stored, the error is
//            reported; when the store works again, the next change stores the rest
//   closed   the page is closed after the first store of the moved files
//
// After every transaction of "move", in each of the last two and in "same", what
// is stored must have each file's text under one name at least, and each file's folder.
import { sleep, until } from './web-cdp.mjs';

const START = '/home/web_user', PROG = '/app';
// what "move" moves out of the program's folder, and where to
const MOVED = { 'big.dat': 'big.dat', 'log.txt': 'log.old', 'over.txt': 'over.txt', 'dir/x.txt': 'dir/x.txt', hollow: 'hollow',
  'solo/y.txt': 'y.txt', 'was.txt': 'was.txt', 'chain.txt': 'c3' };
// the texts that "make" saves and "move" keeps
const TEXTS = ['bbbbbbbb', 'old log', 'new over', 'in dir', 'new in', 'alone', 'was file', 'chained', 'back', 'swap 1', 'swap 2'];

// Runs in the page before its own scripts: every change in IndexedDB goes to
// qbKeep.log and what is stored after each transaction to qbKeep.states, and a
// load with ?fault= gets the fault of the check's kind.
export const keepHook = (kind) => `(() => {
  const params = new URLSearchParams(location.search), part = params.get('args');
  const fault = params.has('fault') ? '${kind}' : '';
  const dbs = {}, dir = (db) => db.name.split(':').pop();
  const wait = (r) => new Promise((res, rej) => { r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
  const q = window.qbKeep = { log: [], states: [], refuse: fault === 'refused' };
  const transaction = IDBDatabase.prototype.transaction;
  // every stored path, with a file's length and the start of its text
  q.stored = async () => {
    const all = {};
    await Promise.all(Object.values(dbs).map(async (db) => {
      const store = transaction.call(db, 'FILE_DATA').objectStore('FILE_DATA');
      const [keys, values] = await Promise.all([wait(store.getAllKeys()), wait(store.getAll())]);
      keys.forEach((k, i) => { const c = values[i].contents; all[k] = c ? c.length + ' ' + new TextDecoder().decode(c.slice(0, 8)) : 'folder'; });
    }));
    return all;
  };
  for (const op of ['put', 'delete']) {
    const f = IDBObjectStore.prototype[op];
    IDBObjectStore.prototype[op] = function (...a) {
      const tx = this.transaction, key = op === 'put' ? a[1] : a[0];
      if (op === 'put' && q.refuse && dir(tx.db) === '${START}') {
        Promise.resolve().then(() => { try { tx.abort(); } catch { /* aborted already */ } });
        throw new DOMException('injected', 'QuotaExceededError');
      }
      q.log.push(op + ' ' + key);
      return f.apply(this, a);
    };
  }
  IDBDatabase.prototype.transaction = function (stores, mode) {
    const tx = transaction.apply(this, arguments);
    dbs[dir(this)] = this;
    if (mode === 'readwrite')
      tx.addEventListener('complete', () => {
        q.log.push('commit ' + dir(this));
        if (part === 'move')
          q.states.push(q.stored());
        if (q.fail && dir(this) === '${START}')
          q.fail();
        if (fault === 'closed' && q.log.some((l) => /big\\.dat$/.test(l)))
          window.qbKeepClose(JSON.stringify(q.log));
      });
    return tx;
  };
  if (fault === 'fill') {
    const open = IDBFactory.prototype.open;
    IDBFactory.prototype.open = function (name, version) {
      if (!name.endsWith(':${PROG}'))
        return open.call(this, name, version);
      const r = {};
      q.fail = () => { q.fail = null; r.onerror({ target: { error: new DOMException('injected', 'UnknownError') }, preventDefault() {} }); };
      if (params.get('fault') === 'first')
        setTimeout(q.fail, 0);
      return r;
    };
  }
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
  const settle = async (pg) => {
    await until('the files to be written back', () => pg.eval('Module.qbrtStorageIdle()'), 30000);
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
    await settle(page);
    return p;
  };
  // what is wrong with a state of the databases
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
  const changes = () => page.eval('qbKeep.log.filter((l) => !l.startsWith("commit"))');
  const errors = [];
  page.on((m) => {
    if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error')
      errors.push(m.params.args.map((a) => a.value ?? a.description).join(' '));
  });

  same('make', (await t.ended(page)).output, runs[0]);
  await settle(page);
  const made = await page.eval('qbKeep.stored()');

  if (kind === 'same') {
    same('look after make', (await load('look', 'the second load')).output, runs[1]);
    same('move', (await load('move', 'the third load')).output, runs[2]);
    const n = await checkStates();
    const spares = (await changes()).filter((l) => /^put .*\.moved$/.test(l));
    if (spares.length !== 1 || !spares[0].endsWith('/swap.txt.moved'))
      fail(`the files that changed places have one spare name, not ${JSON.stringify(spares)}`);
    if (Object.keys(await page.eval('qbKeep.stored()')).some((p) => p.endsWith('.moved')))
      fail('a spare name is still stored');
    same('look after move', (await load('look', 'the fourth load')).output, runs[3]);
    say(`moved files with the times of the stored ones are kept, in ${n} transactions`);
  } else if (kind === 'idle') {
    same('look', (await load('look', 'the second load')).output, runs[1]);
    const log = await changes();
    if (log.length)
      fail(`a load that changes nothing made ${log.length} changes in IndexedDB: ${log.slice(0, 5).join(', ')}`);
    // one new file: the others are not stored again
    await page.eval(`(Module.qbrtFS.writeFile('${PROG}/any.txt', new Uint8Array(1)), 1)`);
    await settle(page);
    const more = await changes();
    if (!more.includes(`put ${PROG}/any.txt`) || more.some((l) => l.startsWith('delete') || /\.(dat|txt)$/.test(l) && !l.endsWith('/any.txt')))
      fail(`one new file made these changes in IndexedDB: ${more.join(', ')}`);
    say('a load that changes nothing stores nothing, and a new file only itself');
  } else if (kind === 'fill') {
    for (const when of ['first', 'last']) {
      await load('look&fault=' + when, `the load with a folder that fails ${when}`, 'unavailable');
      const log = await changes();
      if (log.length)
        fail(`the load with a folder that fails ${when} changed IndexedDB: ${log.slice(0, 5).join(', ')}`);
      if (await page.eval(`Module.qbrtFS.analyzePath('${START}/in1.txt').exists`))
        fail(`the start folder was filled after the other one had failed ${when}`);
      same('look after the failure', (await load('look', 'the load after it')).output, runs[1]);
    }
    say('a folder that cannot be filled costs no stored file');
  } else if (kind === 'refused') {
    // twice, with a load of what is stored in between
    for (const round of [1, 2]) {
      const p = await load('move&fault=1', 'the load with a refused store');
      same('move', p.output, runs[2]);
      await checkStates();
      const reported = await page.eval('Module.qbrtState().storage.error');
      if (!reported.includes(START) || !reported.includes('injected'))
        fail(`the refused store is not in qbrtState().storage.error: '${reported}'`);
      if (errors.splice(0).filter((e) => e.includes(START) && e.includes('injected')).length !== 1)
        fail('the refused store is not in the console, or more than once');
      const now = await page.eval('qbKeep.stored()');
      for (const name in MOVED)
        if (now[`${PROG}/${name}`] !== made[`${PROG}/${name}`])
          fail(`${name} was stored as '${made[`${PROG}/${name}`]}' and is now '${now[`${PROG}/${name}`]}', with its new name not stored`);
      for (const [name, want] of [['stay.txt', '8 new stay'], ['later.txt', '5 later'], ['fresh.txt', '7 fresh 2'],
        ['dir/new.txt', '3 new'], ['gone.txt', undefined]])
        if (now[`${PROG}/${name}`] !== want)
          fail(`another change waits for the refused store: ${name} is '${now[`${PROG}/${name}`]}', not '${want}'`);
      if (round === 1) {
        await load('look', 'the load of what is stored');
        // "make" again, so that the second round starts from the same files
        same('make', (await load('make', 'the second make')).output, runs[0]);
      }
    }
    // the store works again: any change stores what was left
    await page.eval(`(qbKeep.refuse = false, Module.qbrtFS.writeFile('${PROG}/any.txt', new Uint8Array(1)), 1)`);
    await settle(page);
    await checkStates();
    const left = await page.eval('Module.qbrtState().storage.error');
    if (left)
      fail(`qbrtState().storage.error is still '${left}'`);
    same('look after move', (await load('look', 'the last load')).output, runs[3]);
    say('a refused store leaves the old names stored, and is reported');
  } else if (kind === 'closed') {
    const other = await b.page('about:blank', keepHook(kind));
    await other.send('Runtime.addBinding', { name: 'qbKeepClose' });
    const closed = new Promise((res) => other.on((m) => {
      if (m.method === 'Runtime.bindingCalled') {
        other.send('Page.close').catch(() => {});
        res(JSON.parse(m.params.payload));
      }
    }));
    await other.send('Page.navigate', { url: t.url('move&fault=1') });
    await t.begin(other);
    const log = await Promise.race([closed, sleep(30000).then(() => null)]);
    if (!log)
      throw new Error('the moved files were not stored');
    const put = log.indexOf(`put ${START}/big.dat`), stored = put < 0 ? -1 : log.indexOf(`commit ${START}`, put);
    const early = log.slice(0, stored < 0 ? log.length : stored)
      .filter((l) => Object.keys(MOVED).some((name) => l.endsWith(` ${PROG}/${name}`)));
    if (early.length)
      fail(`changed before the new names were stored: ${early.join(', ')}`);
    await sleep(500);
    await load('look', 'the load after the page was closed');
    const wrong = lost(await page.eval('qbKeep.stored()'));
    if (wrong.length)
      fail(`after the page was closed: ${wrong.join('; ')}`);
    say('a page closed in the middle of a move leaves every file stored');
  } else {
    throw new Error('no kind ' + kind);
  }
}
