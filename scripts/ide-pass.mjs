// The parts of scripts/ide-pass.sh that need more than a shell (#790). Not for main.
//
// usage: node scripts/ide-pass.mjs native SAMPLES PROGRAM      shares by function from scripts/ide-pass-sampler.c
//        node scripts/ide-pass.mjs keep-names RUN-PAGE         the kit's link keeps the names of functions
//        node scripts/ide-pass.mjs page [profile] --chrome BIN --url URL
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';

const what = process.argv[2];

// stacks: [weight, names from the innermost out]. A function of the program is F_NAME, S_NAME or qb_main.
function report(stacks, unit) {
  const total = stacks.reduce((n, [w]) => n + w, 0), self = new Map(), all = new Map(), from = new Map();
  const add = (map, key, w) => map.set(key, (map.get(key) ?? 0) + w);
  const program = (n) => /^(F_|S_|qb_main|qbrt_program)/.test(n);
  for (const [w, names] of stacks) {
    add(self, names[0], w);
    for (const n of new Set(names))
      add(all, n, w);
    const at = names.findIndex(program);
    if (at > 0)
      add(from, names[at - 1] + ' < ' + names[at], w);
  }
  const top = (title, map, n) => {
    console.log(title);
    for (const [name, w] of [...map].sort((a, b) => b[1] - a[1]).slice(0, n))
      if (w / total >= 0.002)
        console.log('  ' + (100 * w / total).toFixed(1).padStart(5) + ' %  ' + name);
  };
  console.log('samples: ' + stacks.length + ', ' + unit(total) + ' in all');
  top('in the function itself:', self, 40);
  top('with what it calls:', all, 60);
  top('what the program calls < from where, with all below it:', from, 40);
}

if (what === 'native') {
  const [, , , samples, program] = process.argv, lines = readFileSync(samples, 'latin1').split('\n');
  const maps = lines.filter((l) => l.startsWith('map ')).map((l) => l.split(' ')).map(([, a, b, off, path = '']) => ({ a: parseInt(a, 16), b: parseInt(b, 16), off: parseInt(off, 16), path: path.endsWith('/qb64pe') ? program : path }));
  const symbols = (path, ...args) => {
    try {
      return execFileSync('nm', ['-C', '--defined-only', ...args, path], { encoding: 'latin1', maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'ignore'] })
        .split('\n').map((l) => /^([0-9a-f]+) [tTwWiu] (.*)$/.exec(l)).filter(Boolean).map((m) => [parseInt(m[1], 16), m[2].replace(/@.*/, '')]).sort((x, y) => x[0] - y[0]);
    } catch {
      return [];
    }
  };
  // the address in the file's own numbering: from its program headers
  const known = new Map();
  const file = (path) => {
    if (!known.has(path)) {
      const loads = execFileSync('readelf', ['-lW', path], { encoding: 'latin1' }).split('\n').map((l) => /^ +LOAD +0x([0-9a-f]+) 0x([0-9a-f]+) /.exec(l)).filter(Boolean).map((m) => [parseInt(m[1], 16), parseInt(m[2], 16)]);
      const own = symbols(path);
      known.set(path, { loads, names: own.length ? own : symbols(path, '-D') });
    }
    return known.get(path);
  };
  const short = (path) => path.split('/').pop() || '?';
  const name = (address, inner) => {
    const m = maps.find((x) => address >= x.a && address < x.b);
    if (!m)
      return '?';
    if (!m.path.startsWith('/'))
      return m.path || '?';
    const { loads, names } = file(m.path), at = address - m.a + m.off, load = loads.findLast((l) => at >= l[0]);
    const place = at - load[0] + load[1] - (inner ? 0 : 1);
    let lo = 0, hi = names.length;
    while (lo < hi) {
      const mid = (lo + hi) >> 1;
      if (names[mid][0] <= place) lo = mid + 1; else hi = mid;
    }
    // a stripped library knows few of its names
    return m.path === program && lo ? names[lo - 1][1] : short(m.path);
  };
  const stacks = [];
  for (const l of lines.filter((x) => /^[0-9a-f]+ /.test(x))) {
    const at = l.trim().split(' ').map((x) => parseInt(x, 16));
    // the handler and the signal's return come first
    const names = at.map((a, i) => name(a, i === 2)).slice(2);
    if (names.length)
      stacks.push([1, names]);
  }
  report(stacks, (n) => n + ' ticks');
} else if (what === 'keep-names') {
  const dir = process.argv[3], list = JSON.parse(readFileSync(dir + '/files.json', 'utf8')), path = 'kit/manifest.json';
  const was = readFileSync(dir + '/' + path, 'utf8'), text = was.replace('"--strip-all"', '"--strip-debug"');
  if (text === was)
    throw new Error('no --strip-all in ' + path);
  writeFileSync(dir + '/' + path, text);
  list.files[path] = { ...list.files[path], size: Buffer.byteLength(text), sha256: createHash('sha256').update(text).digest('hex') };
  writeFileSync(dir + '/files.json', JSON.stringify(list));
} else if (what === 'page') {
  const { Browser, until } = await import('./web-cdp.mjs'), { Ide, opt } = await import('./web-ide-test.mjs');
  const profile = opt.names.includes('profile'), browser = await Browser.launch(opt.chrome), t = new Ide();
  const seconds = (ms) => (ms / 1000).toFixed(1) + ' s';
  try {
    // the time of each command of the IDE, by the page's clock
    await t.open(browser, {}, '/ide/source/qb64pe.bas', '', { watch: `window.__load = async (name, root) => Object.fromEntries(await Promise.all((await (await fetch('/' + name + '.json')).json())
      .map(async (p) => [root + p, new Uint8Array(await (await fetch('/' + name + '/' + p.split('/').map(encodeURIComponent).join('/'))).arrayBuffer())])));`, before: `(async () => {
      for (const [path, data] of Object.entries(await __load('tree', '/ide/'))) { FS.mkdirTree(path.replace(/\\/[^/]*$/, '')); FS.writeFile(path, data); }
      const push = qbrtIde.commands.push;
      qbrtIde.commands.push = function (c) { c.at = performance.now(); return push.call(this, c); };
      return 1; })()` });
    if (profile) {
      await t.page.send('Profiler.enable');
      await t.page.send('Profiler.setSamplingInterval', { interval: 1000 });
      await t.page.send('Profiler.start');
    }
    const from = await t.ide('performance.now()'), start = await t.ide('qbrtIde.commands.find((c) => c.command.startsWith("pwd"))?.at ?? 0');
    await t.press('F5');
    await until('the make', async () => (await t.commands('make')).length > 0, 1000000, 500);
    const at = await t.ide('qbrtIde.commands.find((c) => c.command.startsWith("make")).at');
    console.log(`page ${profile ? 'profile' : ''}: make ${seconds(at - from)} after F5, ${seconds(at - start)} after the start of the IDE; its memory ${Math.round(await t.ide('HEAPU8.length') / 1048576)} MB, frames shown ${await t.ide('qbrtPage.frames()')}, drawn ${await t.ide('Module.qbrtState().drawn')}, in ${seconds(await t.ide('performance.now()'))} of the page`);
    if (profile) {
      const { profile: p } = await t.page.send('Profiler.stop');
      const nodes = new Map(p.nodes.map((n) => [n.id, n])), up = new Map(p.nodes.flatMap((n) => (n.children ?? []).map((c) => [c, n.id]))), weights = new Map();
      p.samples.forEach((id, i) => weights.set(id, (weights.get(id) ?? 0) + p.timeDeltas[i]));
      const names = (id) => { const out = []; for (let n = id; n !== undefined; n = up.get(n)) out.push(nodes.get(n).callFrame.functionName || '(anonymous)'); return out; };
      report([...weights].map(([id, w]) => [w, names(id)]), (us) => seconds(us / 1000));
    }
  } finally {
    await browser.close();
  }
}
