// Kept files under any order of writes, NAME, KILL, MKDIR and RMDIR (scripts/web-test.mjs
// --check ops; docs/adr/1067-*.md): runtime/tests/browser/keep_ops.bas does the operations
// given to it, and after every transaction in IndexedDB the rule of ADR-1067 is checked: a
// text that was stored and that the program still has in a file is stored in some file, and
// every stored file is in a stored folder.
//
//   sequences  orders of operations that are hard to store in parts, each with no fault,
//              with a store refused, with a store request that fails, and with the page
//              gone after each transaction
//   random     random operations over a few names, from --seed (default 1), with the same
//              faults, for --batches (default 600) batches or 60 seconds
import { until } from './web-cdp.mjs';

const START = '/home/web_user', PROG = '/app';
// @ is the program's folder and ~ the start folder; the first list is stored before the second
const SEQUENCES = {
  'a save is rotated to the other folder': [['w|@score.dat|V1', 'w|@score.tmp|V2'], ['n|@score.dat|~score.bak', 'n|@score.tmp|@score.dat']],
  'two files change places': [['w|@a|AA', 'w|~b|BB'], ['n|@a|~t', 'n|~b|@a', 'n|~t|~b']],
  'two files change places, the other name stored': [['w|@a|AA', 'w|~b|BB'], ['n|@a|~t', 'y|100', 'n|~b|@a', 'n|~t|~b']],
  'two files change places, each step stored': [['w|@a|AA', 'w|~b|BB'], ['n|@a|~t', 'y|100', 'n|~b|@a', 'y|100', 'n|~t|~b']],
  'two files change places in one folder': [['w|@a|AA', 'w|@b|BB'], ['n|@a|@t', 'n|@b|@a', 'n|@t|@b']],
  'renamed, then moved': [['w|@a|AA'], ['n|@a|@a2', 'n|@a2|~a']],
  'renamed over a stored file': [['w|@c|CC', 'w|@a|AA'], ['n|@c|@a']],
  'a file takes the name of a folder moved out of': [['d|@d', 'w|@d/x|DX', 'w|@c|CC'], ['n|@d/x|~x', 'x|@d', 'n|@c|@d']],
  'a folder takes the name of a file moved away': [['w|@a|AA'], ['n|@a|~a', 'd|@a', 'w|@a/x|AX']],
  'two folders change places': [['d|@d', 'w|@d/x|DX', 'd|~e', 'w|~e/x|EX', 'w|~e/y|EY'], ['n|@d|~t', 'n|~e|@d', 'n|~t|~e']],
  'moved twice, and a new file with the old name': [['w|@a|AA'], ['n|@a|~b', 'w|@a|A2', 'y|30', 'n|~b|@c', 'n|@a|~b']],
};

// In the page before its own scripts. qbOps.stored is what the completed transactions have
// stored, a text for each file, whatever the databases are. It is kept over reloads.
export const opsHook = () => `(() => {
  const q = window.qbOps = { stored: JSON.parse(sessionStorage.qbOps || '{}'), had: new Set(), wrong: [], commits: 0, stopAt: 0, stopped: false, refuse: '', fault: '', time: 0 };
  // files made while time is set have one time
  const now = Date.now;
  Date.now = () => q.time || now.call(Date);
  const text = (c, n) => new TextDecoder().decode(c.subarray(0, n));
  q.local = () => {
    const all = {};
    const walk = (path) => {
      const files = Module.qbrtFS.analyzePath(path).object.contents;
      for (const name in files) {
        const f = files[name], p = path + '/' + name, folder = !ArrayBuffer.isView(f.contents);
        all[p] = folder ? 'folder' : text(f.contents, f.usedBytes);
        if (folder)
          walk(p);
      }
    };
    walk('${PROG}');
    walk('${START}');
    return all;
  };
  q.differs = (a, b) => [...new Set([...Object.keys(a), ...Object.keys(b)])].filter((p) => a[p] !== b[p]).map((p) => p + ' ' + a[p] + '/' + b[p]);
  const check = () => {
    const live = new Set(Object.values(q.local())), stored = new Set(Object.values(q.stored));
    for (const t of q.had)
      if (!live.has(t))
        q.had.delete(t);
      else if (!stored.has(t))
        q.wrong.push(t + ' is stored nowhere after transaction ' + q.commits + ': ' + JSON.stringify(q.stored)), q.had.delete(t);
    for (const t of stored)
      if (t !== 'folder' && live.has(t))
        q.had.add(t);
    for (const p in q.stored) {
      const up = p.replace(/\\/[^/]*$/, '');
      if (up !== '${PROG}' && up !== '${START}' && q.stored[up] !== 'folder')
        q.wrong.push(p + ' is stored in no folder after transaction ' + q.commits);
    }
  };
  const running = new Set(), transaction = IDBDatabase.prototype.transaction, made = IDBObjectStore.prototype.put;
  IDBDatabase.prototype.transaction = function (stores, mode) {
    if (q.stopped)
      throw new DOMException('the page is gone', 'InvalidStateError');
    const tx = transaction.apply(this, arguments);
    if (mode === 'readwrite') {
      running.add(tx);
      tx.addEventListener('abort', () => running.delete(tx));
      tx.addEventListener('complete', () => {
        running.delete(tx);
        if (!tx.qbOps)
          return;
        for (const [path, t] of tx.qbOps)
          t === undefined ? delete q.stored[path] : q.stored[path] = t;
        sessionStorage.qbOps = JSON.stringify(q.stored);
        q.commits++;
        check();
        // as if the page were closed here: nothing is stored any more
        if (q.commits === q.stopAt) {
          q.stopped = true;
          for (const other of running)
            other.abort();
        }
      });
    }
    return tx;
  };
  for (const op of ['put', 'delete']) {
    const f = IDBObjectStore.prototype[op];
    IDBObjectStore.prototype[op] = function (...a) {
      const tx = this.transaction, path = op === 'put' ? a[1] : a[0];
      if (op === 'put' && q.refuse && path.startsWith(q.refuse)) {
        if (q.fault === 'request') {
          // a real request that fails: the key is there
          made.call(this, 0, '~');
          return this.add(0, '~');
        }
        Promise.resolve().then(() => { try { tx.abort(); } catch { /* aborted already */ } });
        throw new DOMException('injected', 'QuotaExceededError');
      }
      // not the note of the versions
      if (path[0] === '/')
        (tx.qbOps ||= []).push([path, op === 'delete' ? undefined : a[0].contents ? text(a[0].contents) : 'folder']);
      return f.apply(this, a);
    };
  }
})()`;

// page has been started; t: { kind, seed, batches, begin, say, fail }
export async function keptOps(page, t) {
  const started = async () => {
    await t.begin(page);
    await until('the files to be filled', () => page.eval(`Module.qbrtState().storage?.state === 'persistent'`));
  };
  const reload = async () => {
    await page.send('Page.reload');
    await until('the page to go', () => page.eval(`!window.qbrtPage || qbrtPage.phase !== 'running'`).catch(() => false));
    await started();
  };
  const idle = () => until('the files to be written back', () => page.eval('Module.qbrtStorageIdle()'), 20000, 5);
  const run = async (ops) => {
    await page.eval(`(Module.qbrtFS.writeFile('/tmp/ops', ${JSON.stringify(ops.join('\n') + '\n')}), 1)`);
    await until('the operations to end', () => page.eval(`!Module.qbrtFS.analyzePath('/tmp/ops').exists`), 30000, 5);
  };
  // files to begin with, all of one time, stored
  const make = async (ops) => {
    await page.eval('(qbOps.time = Date.now(), 1)');
    await run(ops);
    await idle();
    await set({ time: 0 });
  };
  const list = async () => {
    await run([`l|${PROG}/*`, `l|${START}/*`]);
    return page.eval(`(() => { const f = Module.qbrtFS.analyzePath('/tmp/out').object; return new TextDecoder().decode(f.contents.subarray(0, f.usedBytes)); })()`);
  };
  const set = (o) => page.eval(`(Object.assign(qbOps, ${JSON.stringify(o)}), 1)`);
  const wrong = () => page.eval('qbOps.wrong.splice(0)');
  const differs = () => page.eval('qbOps.differs(qbOps.local(), qbOps.stored)');
  const clear = async () => {
    const all = await page.eval('qbOps.local()');
    await run(Object.keys(all).sort().reverse().map((p) => (all[p] === 'folder' ? 'x|' : 'k|') + p));
    await idle();
    const left = await differs();
    if (left.length)
      throw new Error('files are left stored: ' + left.join(', '));
  };
  // after a load the program has what was stored, and sees no other name
  const loaded = async (label) => {
    const left = await differs();
    if (left.length)
      t.fail(`${label}: the next load has other files than were stored (loaded/stored): ${left.join(', ')}`);
    const names = (await list()).split('\n').map((l) => l.trim()).filter((l) => l && !l.endsWith('/')).sort().join(' ');
    const want = (await page.eval('Object.entries(qbOps.stored)')).filter(([p, v]) => v !== 'folder' && p.lastIndexOf('/') === (p.startsWith(PROG + '/') ? PROG : START).length)
      .map(([p]) => p.replace(/.*\//, '')).sort().join(' ');
    if (names !== want)
      t.fail(`${label}: _FILES$ gives '${names}', not '${want}'`);
  };
  await started();

  if (t.kind === 'sequences') {
    const at = (l) => l.map((o) => o.replace(/@/g, PROG + '/').replace(/~/g, START + '/'));
    let faults = 0, stops = 0;
    for (const name in SEQUENCES) {
      const [before, ops] = SEQUENCES[name].map(at);
      for (const [refuse, fault] of [['', ''], [START, 'refused'], [PROG, 'refused'], [START, 'request'], [PROG, 'request']]) {
        const label = name + (refuse ? `, ${refuse} ${fault}` : '');
        await make(before);
        await set({ refuse, fault });
        await run(ops);
        await idle();
        const bad = await wrong();
        // the store works again: the next change stores the rest
        await set({ refuse: '' });
        await run([`w|${START}/more|more`]);
        await idle();
        bad.push(...await wrong());
        const left = await differs();
        if (left.length)
          bad.push('in the end not stored as it is (has/stored): ' + left.join(', '));
        if (bad.length)
          t.fail(`${label}: ${bad.slice(0, 3).join('; ')}`);
        faults++;
        await clear();
      }
      for (let stop = 1; ; stop++) {
        await make(before);
        await set({ stopAt: stop + await page.eval('qbOps.commits') });
        await run(ops);
        await idle();
        const label = `${name}, the page gone after transaction ${stop}`;
        const bad = await wrong(), stopped = await page.eval('qbOps.stopped');
        await reload();
        if (bad.length)
          t.fail(`${label}: ${bad.join('; ')}`);
        await loaded(label);
        await clear();
        if (!stopped)
          break;
        stops++;
      }
    }
    t.say(`${Object.keys(SEQUENCES).length} sequences, ${faults} runs with and without a fault, ${stops} stops after a transaction`);
  } else if (t.kind === 'random') {
    let seed = t.seed, texts = 0, batch = 0, stops = 0, refused = 0;
    const random = (n) => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return (seed >> 8) % n; };
    const names = [PROG, START].flatMap((d) => ['a', 'b', 'c', 'd', 'd/a', 'a.moved'].map((n) => d + '/' + n));
    const name = () => names[random(names.length)], folder = () => names[random(2) * 6 + 3];
    const past = [];
    const end = Date.now() + t.seconds * 1000;
    let found = 0;
    while (batch < t.batches && Date.now() < end && found < 5) {
      batch++;
      const ops = [];
      for (let i = 1 + random(8); i > 0; i--) {
        const o = random(14);
        ops.push(o < 3 ? `w|${name()}|t${++texts}` : o < 10 ? `n|${name()}|${name()}` : o === 10 ? 'k|' + name() :
          o === 11 ? 'd|' + folder() : o === 12 ? 'x|' + folder() : 'y|' + (2 + random(10)));
      }
      const f = random(6), refuse = f === 0 ? START : f === 1 ? PROG : '', fault = random(2) ? 'refused' : 'request';
      // the page is gone after one of the next transactions
      const stop = random(12) === 0 ? 1 + random(3) : 0;
      const waits = random(3), compares = random(2);
      if (refuse)
        refused++;
      await set({ refuse, fault, stopAt: stop && stop + await page.eval('qbOps.commits') });
      past.push(`${refuse && `${refuse} ${fault}: `}${ops.join(' ; ')}${stop ? ` ; gone after ${stop}` : ''}`);
      if (past.length > 5)
        past.shift();
      const report = (s) => { found++; t.fail(`seed ${t.seed}, batch ${batch}: ${s}\n  ${past.join('\n  ')}`); };
      await run(ops);
      if (stop || waits)
        await idle();
      await set({ stopAt: 0 });
      if (await page.eval('qbOps.stopped')) {
        stops++;
        for (const s of await wrong())
          report(s);
        await reload();
        await loaded(`seed ${t.seed}, batch ${batch}`);
      } else if (!refuse && compares) {
        // what a refused store left is stored with the next change
        await run([`w|${START}/more|more ${batch}`]);
        await idle();
        const left = await differs();
        if (left.length)
          report('not stored as it is (has/stored): ' + left.join(', '));
      }
      for (const s of await wrong())
        report(s);
    }
    t.say(`seed ${t.seed}: ${batch} batches, ${texts} files written, ${await page.eval('qbOps.commits')} transactions since the last load, ${refused} batches with a refused store, ${stops} stops, ${found} losses`);
  } else {
    throw new Error('no kind ' + t.kind);
  }
}
