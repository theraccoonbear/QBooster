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
//   tabs     (keep_ops.bas) two tabs find the files of an earlier version at once: one
//            waits after each step of the move while the other goes on, by one step or to
//            the end, or opens the old database late. Each starts with every file, no old
//            file replaces what the other tab has saved, and a save in each loses none. Then
//            both change the same files: none is lost, and there is a copy of each
//
// scripts/web-test-ops.mjs checks the rule of ADR-1067 for other orders of operations.
import { isDeepStrictEqual } from 'node:util';
import { sleep, until } from './web-cdp.mjs';

const START = '/home/web_user', PROG = '/app';
// the texts that "make" saves and "move" keeps
const TEXTS = ['bbbbbbbb', 'old log', 'new over', 'in dir', 'new in', 'alone', 'was file', 'chained', 'back', 'swap 1', 'swap 2'];

// what an earlier version has stored, and what is left after CHANGES
const OLD = [['a.txt', 'a old', 10], ['c.txt', 'c old', 20], ['dir', null], ['dir/x.txt', 'x old', 15], ['edit.txt', 'edit old', 15], ['gone.txt', 'gone', 15]]
  .map(([p, ...rest]) => [PROG + '/' + p, ...rest]);
const CHANGES = [`n|${PROG}/c.txt|${PROG}/a.txt`, `w|${PROG}/c.txt|c new`, `w|${PROG}/edit.txt|edit new`, `k|${PROG}/gone.txt`];
const CHANGED = { 'a.txt': '5 c old', 'c.txt': '5 c new', dir: 'folder', 'dir/x.txt': '5 x old', 'edit.txt': '8 edit new' };

// Runs in the page before its own scripts: every change in IndexedDB goes to
// qbKeep.log and what is stored after each transaction of "move" to
// qbKeep.states, and a load with ?fault= gets that fault. With ?hold=N the page does not
// go on after N steps of its start (a database opened, a transaction completed) until
// qbKeep.go raises the number; with ?slow=MS it opens the old databases that much later.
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
    // without the note of what has been moved
    return Object.fromEntries(keys.map((k, i) => [k, values[i].contents ?
      values[i].contents.length + ' ' + new TextDecoder().decode(values[i].contents.slice(0, 8)) : 'folder']).filter(([k]) => k[0] === '/'));
  };
  // what the program has, in the same form
  q.local = () => {
    const all = {};
    const walk = (path) => {
      const files = Module.qbrtFS.analyzePath(path).object.contents;
      for (const name in files) {
        const f = files[name], p = path + '/' + name;
        if (ArrayBuffer.isView(f.contents))
          all[p] = f.usedBytes + ' ' + new TextDecoder().decode(f.contents.slice(0, Math.min(8, f.usedBytes)));
        else
          all[p] = 'folder', walk(p);
      }
    };
    walk('${PROG}');
    walk('${START}');
    return all;
  };
  const waiting = [];
  q.done = 0;
  q.steps = params.has('hold') ? +params.get('hold') : Infinity;
  q.go = (n) => {
    q.steps = n;
    while (waiting.length && waiting[0].step <= n)
      waiting.shift().run();
  };
  const hold = (target, ...events) => {
    if (params.has('hold'))
      for (const event of events)
        Object.defineProperty(target, 'on' + event, { set(f) {
          target.addEventListener(event, (e) => {
            const step = ++q.done;
            step <= q.steps ? f(e) : waiting.push({ step, run: () => f(e) });
          });
        } });
    return target;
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
  // files of a text and an age in seconds at the time now, or folders
  q.put = async (name, files, now = Date.now()) => {
    const entries = files.map(([k, t, age]) => [k, t === null ? { timestamp: new Date(now), mode: 16877 } :
      { timestamp: new Date(now - 1000 * age), mode: 33206, contents: new TextEncoder().encode(t) }]);
    if (name !== 'files')
      return q.old(name, entries);
    const db = await wait(open.call(indexedDB, prefix + name)), store = transaction.call(db, 'FILE_DATA', 'readwrite').objectStore('FILE_DATA');
    await Promise.all(entries.map(([k, v]) => wait(put.call(store, v, k))));
    db.close();
  };
  // as a first load after the update finds it
  q.fresh = async (name, files, now) => {
    const db = await wait(open.call(indexedDB, prefix + 'files'));
    await wait(clear.call(transaction.call(db, 'FILE_DATA', 'readwrite').objectStore('FILE_DATA')));
    db.close();
    await q.put(name, files, now);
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
    return hold(tx, 'complete');
  };
  IDBFactory.prototype.open = function (name) {
    if (params.has('slow') && name !== prefix + 'files') {
      const r = { get result() { return this.real.result; }, get transaction() { return this.real.transaction; } };
      setTimeout(() => {
        r.real = open.apply(this, arguments);
        for (const on of ['onupgradeneeded', 'onsuccess', 'onerror'])
          r.real[on] = (e) => r[on](e);
      }, +params.get('slow'));
      return r;
    }
    if (!(fault === 'open' && name === prefix + 'files' || fault === 'open-old' && name === prefix + '${PROG}'))
      return hold(open.apply(this, arguments), 'success', 'error');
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

// Two tabs at the first load after the update; page is a third one, which puts the old files there
async function keepTabs(b, page, t) {
  let bad = 0, runs = 0;
  const tabs = [await b.page('about:blank', keepHook(t.kind)), await b.page('about:blank', keepHook(t.kind))];
  const [one, two] = tabs;
  const start = async (tab, query) => {
    await tab.send('Page.navigate', { url: t.url(query) });
    await until('the tab to load', () => tab.eval(`location.search.includes('args=${query}&') && !!window.qbrtPage`).catch(() => false), 30000, 5);
    await t.begin(tab);
  };
  const running = (tab) => until('the files to be filled', async () => {
    const [state, error] = await tab.eval("['state', 'error'].map((k) => Module.qbrtState().storage?.[k])");
    if (state === 'unavailable')
      throw new Error('a tab keeps no files: ' + error);
    return state === 'persistent';
  }, 20000, 5);
  // the tab stands still after its step n, with the next one done, or it has started
  const at = (tab, n) => until('a step of the move', () => tab.eval(`qbKeep.done > ${n} || Module.qbrtState().storage?.state === 'persistent'`), 20000, 2);
  const go = (tab, n) => tab.eval(`(qbKeep.go(${n}), 1)`);
  const rest = async (tab) => { await go(tab, 'Infinity'); await running(tab); };
  const run = async (tab, ops) => {
    await tab.eval(`(Module.qbrtFS.writeFile('/tmp/ops', ${JSON.stringify(ops.join('\n') + '\n')}), 1)`);
    await until('the operations to end', () => tab.eval(`!Module.qbrtFS.analyzePath('/tmp/ops').exists && Module.qbrtStorageIdle()`), 20000, 5);
  };
  const local = (tab) => tab.eval('qbKeep.local()');
  const paths = (o) => Object.fromEntries(Object.entries(o).map(([p, v]) => [PROG + '/' + p, v]));
  const all = Object.fromEntries(OLD.map(([p, text]) => [p, text === null ? 'folder' : text.length + ' ' + text.slice(0, 8)]));
  const changed = paths(CHANGED);
  const saved = { ...all, [PROG + '/one.txt']: '3 one', [START + '/two.txt']: '3 two' };
  // files that differ from want; others beside them are no matter
  const differs = (got, want) => Object.keys(want).filter((p) => got[p] !== want[p]).map((p) => `${p} is '${got[p]}', not '${want[p]}'`);
  const check = (what, got, want) => {
    const wrong = differs(got, want);
    if (want === changed)
      wrong.push(...Object.keys(got).filter((p) => !(p in want)).map((p) => p + ' is there again'));
    if (wrong.length && ++bad <= 5)
      t.fail(`${what}: ${wrong.join('; ')}`);
  };
  const put = (how, now) => page.eval(`qbKeep.${how}('${PROG}', ${JSON.stringify(OLD)}, ${now}).then(() => 1)`);
  // both have started: each has every file and saves one; the last to save is loaded again
  const both = async (what) => {
    runs++;
    for (const [i, tab] of tabs.entries())
      check(`${what}: tab ${i + 1} started`, await local(tab), all);
    await run(one, [`w|${PROG}/one.txt|one`]);
    await run(two, [`w|${START}/two.txt|two`]);
    check(`${what}: stored after a save in each`, await page.eval('qbKeep.stored()'), saved);
  };
  const again = async (what) => {
    await start(two, 'x');
    await running(two);
    check(`${what}: loaded again`, await local(two), saved);
  };

  // how many steps the start has
  await put('fresh', Date.now());
  await start(one, 'x&hold=1000');
  await running(one);
  const steps = await one.eval('qbKeep.done');
  if (steps < 6)
    throw new Error(`the move was not seen: ${steps} steps`);

  for (const slow of [300, 1500]) {
    const what = `the second tab opens the old database ${slow} ms later`;
    await put('fresh', Date.now());
    await start(two, 'x&slow=' + slow);
    await start(one, 'x');
    await Promise.all(tabs.map(running));
    await both(what);
    await again(what);
  }

  // the second tab stands between two steps while the first starts, and its program changes files
  for (let j = 0; j < steps; j++) {
    const what = `the second tab after step ${j} while the first starts and saves`, now = Date.now();
    await put('fresh', now);
    await start(two, 'x&hold=' + j);
    await at(two, j);
    await start(one, 'x');
    await running(one);
    check(what + ': tab 1 started', await local(one), all);
    await run(one, CHANGES);
    await rest(two);
    // it has read the files before or after the changes only when it was at its last step
    if (j < steps - 1)
      check(what + ': tab 2 started', await local(two), changed);
    check(what + ': stored', await page.eval('qbKeep.stored()'), changed);
    runs++;
    if (j === 0) {
      // a tab with the earlier version stores its files again: those that it has not changed stay as they are
      await put('put', now);
      await start(two, 'x');
      await running(two);
      check('old files stored again by an earlier version', await local(two), changed);
      await page.eval(`qbKeep.put('${PROG}', [['${PROG}/gone.txt', 'saved', 0]]).then(() => 1)`);
      await start(two, 'x');
      await running(two);
      check('a file saved by an earlier version', await local(two), { ...changed, [PROG + '/gone.txt']: '5 saved' });
    }
  }

  // a tab with the earlier version saves a file while another tab stands after step j of the move
  for (let j = 0; j < steps; j++) {
    await put('fresh', Date.now());
    await start(one, 'x&hold=' + j);
    await at(one, j);
    await page.eval(`qbKeep.put('${PROG}', [['${PROG}/edit.txt', 'later', 0]]).then(() => 1)`);
    await rest(one);
    await start(two, 'x');
    await running(two);
    check(`a file saved by an earlier version while a tab is after step ${j}`, await local(two), { ...all, [PROG + '/edit.txt']: '5 later' });
    runs++;
  }

  // the first tab after step i, the second after step j; then the first goes on, by one step or to the end, and then the second
  for (let i = 0; i < steps; i++)
    for (let j = 0; j < steps; j++)
      for (const end of [false, true]) {
        const what = `tab 1 after step ${i}, tab 2 after step ${j}, tab 1 ${end ? 'to its end' : 'one step'}`;
        await put('fresh', Date.now());
        await start(one, 'x&hold=' + i);
        await at(one, i);
        await start(two, 'x&hold=' + j);
        await at(two, j);
        if (end)
          await rest(one);
        else
          await go(one, i + 1), await at(one, i + 1);
        await rest(two);
        await rest(one);
        await both(what);
      }
  await again('after the last run');

  // both change and delete the same files
  await put('fresh', Date.now());
  for (const tab of tabs) {
    await start(tab, 'x');
    await running(tab);
  }
  const at2 = (p) => PROG + '/' + p;
  await run(one, [`w|${at2('edit.txt')}|from one`, `k|${at2('gone.txt')}`, `w|${at2('dir/x.txt')}|x new`]);
  await run(two, [`w|${at2('edit.txt')}|from two`, `k|${at2('dir/x.txt')}`]);
  const both1 = { ...paths({ 'a.txt': '5 a old', 'c.txt': '5 c old', dir: 'folder', 'dir/x.txt': '5 x new', 'edit.txt': '8 from two', 'edit-copy1.txt': '8 from one' }) };
  const only = (what, got, want) => {
    check(what, got, want);
    const more = Object.keys(got).filter((p) => !(p in want));
    if (more.length)
      bad++, t.fail(`${what}: more files are there: ${more.join(', ')}`);
  };
  only('stored after both changed the same files', await page.eval('qbKeep.stored()'), both1);
  const copies = await two.eval('JSON.stringify(Module.qbrtState().storage.copies)'), told = JSON.stringify([{ file: at2('edit.txt'), copy: at2('edit-copy1.txt') }]);
  if (copies !== told)
    bad++, t.fail(`the copies of the second tab are ${copies}, not ${told}`);
  // at the same moment: whichever is first
  await Promise.all([run(one, [`w|${at2('c.txt')}|c one`]), run(two, [`w|${at2('c.txt')}|c two`])]);
  const now = await page.eval('qbKeep.stored()'), last = now[at2('c.txt')] === '5 c one' ? ['5 c one', '5 c two'] : ['5 c two', '5 c one'];
  const both2 = { ...both1, ...paths({ 'c.txt': last[0], 'c-copy1.txt': last[1] }) };
  only('stored after both changed a file at once', now, both2);
  await start(one, 'x');
  await running(one);
  only('loaded after it', await local(one), both2);
  runs++;
  if (!bad)
    t.say(`${runs} orders of the ${steps} steps of two tabs: each starts with every file, and none is lost by a save in each`);
  else
    t.fail(`${bad} checks failed in ${runs} orders of the ${steps} steps of two tabs`);
}

// b the browser, page its first page, on which "make" has been started;
// t: { kind, runs, url(args), begin, ended, say, fail }
export async function keepFaults(b, page, t) {
  const { kind, runs } = t;
  if (kind === 'tabs')
    return keepTabs(b, page, t);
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
