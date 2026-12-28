// The steps of the trial in headless Chrome (#729, #318). Called by scripts/ide-in-page.sh.
//
// usage: node scripts/ide-in-page.mjs --chrome BIN --url URL --base URL --out DIR --slow N STEP
//   build native|page WORKERS [SECONDS]   the Builder of the run page builds the IDE, from the C that the native
//                                         qbooster wrote or with the qbooster in the page; the module goes to
//                                         DIR/SOURCE-WORKERS. Then the page starts it in its frame
//   itself                                in the IDE: its own source opened, F5, and what comes of it
// Prints numbers, names of parts and kinds of failures, never a line of the source, of the C or of the
// screen: CI's logs are public (#708).
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { Browser, sleep, until } from './web-cdp.mjs';
import { Ide, SCREEN, opt, readScreen } from './web-ide-test.mjs';

const [step, ...args] = opt.names;
const MB = (n) => Math.round(n / 1048576) + ' MB';
const seconds = (ms) => (ms / 1000).toFixed(1) + ' s';
const sha256 = (data) => createHash('sha256').update(data).digest('hex');
const meminfo = (name) => Number(new RegExp('^' + name + ': +(\\d+)', 'm').exec(readFileSync('/proc/meminfo', 'latin1'))[1]) * 1024;

// Chrome's processes once a second, their shared pages counted once: the largest sum, the largest process, and
// the least memory that the machine had left
class Sampler {
  constructor() {
    this.reset();
    this.timer = setInterval(() => this.take(), 1000);
  }
  reset() {
    Object.assign(this, { all: 0, one: 0, left: Infinity });
  }
  take() {
    let all = 0;
    for (const pid of readdirSync('/proc').filter((p) => /^\d+$/.test(p)))
      try {
        if (!readFileSync(`/proc/${pid}/cmdline`, 'latin1').startsWith(opt.chrome))
          continue;
        const pss = Number(/^Pss: +(\d+)/m.exec(readFileSync(`/proc/${pid}/smaps_rollup`, 'latin1'))[1]) * 1024;
        all += pss;
        this.one = Math.max(this.one, pss);
      } catch {
        // ended
      }
    this.all = Math.max(this.all, all);
    this.left = Math.min(this.left, meminfo('MemAvailable'));
  }
  end() {
    this.take();
    const text = `peak of Chrome ${MB(this.all)}, of its largest process ${MB(this.one)}; the machine had ${MB(this.left)} left at least`;
    this.reset();
    return text;
  }
}

// what a tool said, without anything of the source
function filtered(text) {
  if (!text)
    return '';
  const file = opt.out + '/said.log';
  writeFileSync(file, text);
  return execFileSync('node', ['scripts/web-ide-log.mjs', file], { encoding: 'utf8' }).trim();
}
// an exception's text: its own words only
const plain = (text) => (/^[\w .,:()[\]-]{0,400}$/.test(text) ? text : /^\w*(Error|Exception)?/.exec(text)[0] + ' (' + text.length + ' characters, not shown)');

// In the page, before its scripts: each run of a tool in a worker, and window.__files as the answer of
// qbooster when there are any
const WATCH = `window.__tools = []; window.__workers = 0; {
  const post = Worker.prototype.postMessage, seen = new Map();
  // the listener is there before the Builder's, whose next run would else be taken for the one that ended
  window.Worker = class extends Worker {
    constructor(...given) {
      super(...given);
      const mine = { worker: ++window.__workers, run: null };
      seen.set(this, mine);
      this.addEventListener('message', ({ data }) => {
        if (mine.run)
          Object.assign(mine.run, { ms: performance.now() - mine.run.at, memory: data.memory, status: data.status, out: Object.values(data.files ?? {}).reduce((n, f) => n + f.length, 0) });
        mine.run = null;
      });
    }
  };
  Worker.prototype.postMessage = function (m, ...rest) {
    if (m.tool) {
      const input = m.args.at(-1).split('/').pop();
      seen.get(this).run = { worker: seen.get(this).worker, tool: m.tool, input: m.tool === 'clang' ? input : '', step: m.tool !== 'clang' ? '' : input.endsWith('.bc') ? 'object from .bc' : m.args.includes('-emit-llvm') ? 'to .bc' : 'object', at: performance.now() };
      __tools.push(seen.get(this).run);
      if (m.tool === 'qbooster' && window.__files) {
        seen.get(this).run.tool = 'given C';
        setTimeout(() => this.dispatchEvent(new MessageEvent('message', { data: { status: 0, text: '', reason: '', memory: 0, files: __files } })));
        return;
      }
    }
    return post.call(this, m, ...rest);
  };
}
window.__load = async (name, root) => Object.fromEntries(await Promise.all((await (await fetch('/' + name + '.json')).json())
  .map(async (p) => [root + p, new Uint8Array(await (await fetch('/' + name + '/' + p.split('/').map(encodeURIComponent).join('/'))).arrayBuffer())])));
window.__base64 = (bytes) => { let s = ''; for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768)); return btoa(s); };`;

function report(runs, workers) {
  for (const r of runs.filter((x) => x.tool !== 'clang'))
    console.log(`  ${r.tool}: ${seconds(r.ms ?? NaN)}, ${MB(r.memory)}, ${r.out} bytes out, status ${r.status}`);
  const compiles = runs.filter((x) => x.tool === 'clang'), done = compiles.filter((x) => x.ms !== undefined);
  console.log(`  workers started: ${workers}; runs of clang: ${compiles.length}, of which ended ${done.length}, together ${seconds(done.reduce((n, r) => n + r.ms, 0))}`);
  for (let w = 1; w <= workers; w++) {
    const mine = runs.filter((r) => r.worker === w && r.ms !== undefined);
    console.log(`  worker ${w}: ${mine.length} runs, ${seconds(mine.reduce((n, r) => n + r.ms, 0))}, largest tool ${MB(Math.max(0, ...mine.map((r) => r.memory)))}`);
  }
  const line = (r) => console.log(`    ${r.input} ${r.step}: ${seconds(r.ms ?? NaN)}, ${MB(r.memory ?? NaN)}, ${r.out} bytes, status ${r.status}`);
  console.log('  the compiles with the most memory:');
  done.toSorted((a, b) => b.memory - a.memory).slice(0, 6).forEach(line);
  console.log('  the longest:');
  done.toSorted((a, b) => b.ms - a.ms).slice(0, 6).forEach(line);
  const twice = compiles.filter((r) => r.step !== 'object');
  console.log(`  compiled twice: ${new Set(twice.map((r) => r.input.replace(/bc$/, 'c'))).size} parts`);
  twice.forEach(line);
  const open = compiles.filter((r) => r.ms === undefined);
  if (open.length)
    console.log('  not ended: ' + open.map((r) => `${r.input} ${r.step}`).join(', '));
}

async function build(source, workers, limit = '120') {
  const sampler = new Sampler(), browser = await Browser.launch(opt.chrome);
  let ok = false;
  const contexts = [];
  try {
    const page = await browser.page(opt.base + 'run/index.html', WATCH);
    page.on((m) => {
      if (m.method === 'Runtime.executionContextCreated')
        contexts.push({ id: m.params.context.id, frame: m.params.context.auxData.frameId });
    });
    const main = (await page.send('Page.getFrameTree')).frameTree.frame.id;
    await until('the page', () => page.eval('!!window.qbrtRun?.builder'));
    console.log(`${source === 'native' ? 'C of the native qbooster' : 'qbooster in the page'}, ${workers} worker(s), limit ${limit} s for a run of a tool`);
    await page.eval(`(async () => {
      if ('${source}' === 'native') { __files = await __load('native', ''); __given = [['program.bas', { 'program.bas': '' }]]; }
      else __given = [['/ide/source/qb64pe.bas', await __load('tree', '/ide/')]];
      __stage = await __load('stage', '/app/');
      return 1; })()`);
    sampler.end();
    const start = Date.now();
    const r = await page.eval(`(async () => {
      try {
        const { wasm, glue, ...built } = await new qbrtRun.Builder({ workers: ${Number(workers)}, seconds: ${Number(limit)} }).build(...__given[0]);
        window.__built = { wasm, glue };
        return { built, size: wasm.length };
      } catch (e) { return { kind: e.kind ?? '', part: e.part ?? '', text: e.text ?? '', message: e.kind ? e.message : String(e) }; }
    })()`);
    const took = Date.now() - start, memory = sampler.end();
    const { runs, count } = await page.eval('({ runs: __tools, count: __workers })');
    if (!r.built) {
      console.log(`  the build FAILED after ${seconds(took)}: ${r.kind || 'exception'} ${r.part}: ${plain(r.message)}`);
      console.log('  ' + filtered(r.text).replaceAll('\n', '\n  '));
    } else {
      const { ms, parts, compiled, memory: largest, text } = r.built;
      console.log(`  built in ${seconds(took)}: ${Object.entries(ms).map(([k, v]) => k + ' ' + seconds(v)).join(', ')}`);
      console.log(`  ${parts} parts, ${compiled.length} compiled, module ${r.size} bytes, largest tool ${MB(largest)}, ${text.length} characters printed by the tools`);
      if (text)
        console.log('  ' + filtered(text).replaceAll('\n', '\n  '));
    }
    console.log('  ' + memory);
    report(runs, count);
    if (!r.built)
      return false;
    const dir = `${opt.out}/${source}-${workers}`, [wasm, glue] = await page.eval('[__base64(__built.wasm), __base64(__built.glue)]');
    mkdirSync(dir, { recursive: true });
    writeFileSync(dir + '/program.wasm', Buffer.from(wasm, 'base64'));
    writeFileSync(dir + '/program.js', Buffer.from(glue, 'base64'));
    console.log('  SHA-256 of the module: ' + sha256(Buffer.from(wasm, 'base64')));
    if (source === 'page') {
      const same = await page.eval(`(async () => { const native = await __load('native', ''); const names = Object.keys(native); return [names.length, __tools[0].out, names.reduce((n, k) => n + native[k].length, 0)]; })()`);
      console.log(`  C: ${same[1]} bytes in the page, ${same[2]} bytes in ${same[0]} files natively`);
    }

    // in this page, in the frame of every program; the frame has no service for SHELL
    sampler.end();
    const began = Date.now();
    await page.eval(`(async () => {
      const { ProgramFrame } = await import('/run/frame.mjs');
      window.__state = [];
      const say = (what) => (...more) => { __state.push([what, ...more.map(String)].join(' ')); };
      new ProgramFrame(document.getElementById('screen'), { wasm: __built.wasm, glue: __built.glue, args: [], files: __stage },
        { started: say('started'), output: say('output'), ended: say('ended'), crashed: say('crashed'), failed: say('failed') });
      return 1; })()`);
    ok = await frame(page, contexts, main, () => page.eval('__state'), 120000);
    console.log(`  started in the page's frame: ${ok ? 'the screen of the IDE appeared after ' + seconds(Date.now() - began) : 'NO screen'}; states: ${(await page.eval('__state')).map(plain).join(', ')}`);
    console.log('  ' + sampler.end());
  } finally {
    clearInterval(sampler.timer);
    await browser.close();
  }
  return ok;
}

// Whether a frame shows the screen of the IDE: 960 pixels wide, and with the words of its menu bar
async function frame(page, contexts, main, state, ms) {
  let last = '';
  for (const end = Date.now() + ms; Date.now() < end; await sleep(500)) {
    const context = contexts.findLast((c) => c.frame !== main);
    if (!context)
      continue;
    const r = await page.send('Runtime.evaluate', { expression: `typeof qbrtPage === 'object' && qbrtPage.frames() > 0 && document.getElementById('canvas').width === 960 && ${SCREEN}`, contextId: context.id, returnByValue: true }).catch(() => null);
    const rows = r?.result?.value;
    if (Array.isArray(rows)) {
      const lines = readScreen(rows);
      last = `${lines.length} rows, ${lines.filter(Boolean).length} with text; words of the menu: ${['File', 'Edit', 'View', 'Search', 'Run', 'Options', 'Help'].filter((w) => lines.some((l) => l.includes(w))).join(' ') || 'none'}`;
      if (/File +Edit +View +Search/.test(lines[0])) {
        console.log('  the frame: ' + last + ', the menu bar is there');
        return true;
      }
    }
    if ((await state()).some((s) => /^(ended|crashed|failed)/.test(s)))
      break;
  }
  console.log('  the frame: ' + (last || 'no window of the IDE'));
  return false;
}

async function itself() {
  const sampler = new Sampler(), browser = await Browser.launch(opt.chrome), t = new Ide();
  let ok = false;
  const wasm = async () => MB(await t.ide('HEAPU8.length'));
  // the line at the bottom of the IDE's window, by what it says of its own check
  const status = async () => {
    const text = (await t.lines()).slice(-8).join(' ');
    return /\bOK\b/.test(text) ? 'OK' : /on line (\d+)/.exec(text)?.[0] ?? (/\.\.\./.test(text) ? 'at work' : 'something else');
  };
  try {
    let start = Date.now();
    await t.open(browser, {}, '/ide/source/qb64pe.bas', WATCH + `; window.__given = null;`, `(async () => {
      window.__given = await __load('stage', '/app/');
      for (const [path, data] of Object.entries(await __load('tree', '/ide/'))) { FS.mkdirTree(path.replace(/\\/[^/]*$/, '')); FS.writeFile(path, data); }
      return 1; })()`);
    console.log(`opened: the IDE's screen after ${seconds(t.shown)}, all still after ${seconds(Date.now() - start)}; status: ${await status()}; IDE's memory ${await wasm()}`);
    // it checks the lines after it has loaded them
    let last = '', since = Date.now();
    for (const end = Date.now() + 1800000; Date.now() < end && Date.now() - since < 60000; await sleep(2000)) {
      const now = await status();
      if (now !== last) {
        console.log(`  ${seconds(Date.now() - start)}: ${now}`);
        last = now;
        since = Date.now();
      }
      if (now === 'OK')
        break;
    }
    console.log(`  IDE's memory ${await wasm()}; ${sampler.end()}`);

    start = Date.now();
    await t.press('F5');
    await until('the make', async () => (await t.commands('make')).length > 0, 2700000, 1000)
      .catch(async (e) => { console.log(`F5: no build after ${seconds(Date.now() - start)}; status: ${await status()}`); throw e; });
    console.log(`F5: the IDE asked for the build after ${seconds(Date.now() - start)}; IDE's memory ${await wasm()}; ${sampler.end()}`);
    await until('the build', async () => (await t.commands('make')).at(-1) !== null, 2700000, 1000);
    const result = (await t.commands('make')).at(-1);
    const { built, times, runs, count } = await t.ide('({ built: qbrtIde.built ?? null, times: qbrtIde.times, runs: __tools, count: __workers })');
    console.log(`the build ended with ${result} after ${seconds(Date.now() - start)} from F5; ${built ? `${built.parts} parts, ${Object.entries(built.ms).map(([k, v]) => k + ' ' + seconds(v)).join(', ')}` : 'nothing built'}; ${sampler.end()}`);
    report(runs, count);
    if (result !== 0) {
      const box = await t.ide('document.getElementById("ide-text").textContent');
      const log = await t.ide(`(() => { const to = />>\\s*"?([^"\\s]+)/.exec(qbrtIde.commands.findLast((c) => c.command.startsWith('make')).command); try { return new TextDecoder().decode(FS.readFile(to[1])); } catch { return ''; } })()`);
      console.log('  the log: ' + filtered(log).replaceAll('\n', '\n  '));
      console.log('  the page says: ' + plain(box.split('\n')[0]) + '\n  ' + filtered(box.split('\n').slice(1).join('\n')).replaceAll('\n', '\n  '));
      return false;
    }
    await until('the program', () => t.ide('qbrtIde.times.started !== undefined'), 60000);
    ok = await frame(t.page, t.contexts, t.main, async () => [await t.ide('document.getElementById("ide-state").textContent')].map((s) => (/ended/.test(s) ? 'ended' : /stopped/.test(s) ? 'crashed' : 'running')), 120000);
    console.log(`the IDE started from the IDE: ${ok ? 'its screen appeared' : 'NO screen; ' + plain(await t.ide('document.getElementById("ide-state").textContent'))}, ${seconds(Date.now() - start)} from F5; ${sampler.end()}`);
  } catch (e) {
    console.log('stopped: ' + plain(e.message.split('\n')[0]));
    console.log(`  commands: ${await Promise.race([t.ide('qbrtIde.commands.map((c) => c.command.split(" ")[0] + ":" + c.status).join(" ")'), sleep(5000)]).catch(() => '')}; exceptions in the page: ${(t.log ?? []).filter((l) => l.startsWith('exception')).map((l) => plain(l.split('\n')[0].slice(11))).slice(-3).join('; ') || 'none'}`);
    console.log('  ' + sampler.end());
  } finally {
    clearInterval(sampler.timer);
    await browser.close();
  }
  return ok;
}

console.log(`machine: ${readFileSync('/proc/cpuinfo', 'latin1').match(/^processor/gm).length} processors, ${MB(meminfo('MemTotal'))} memory, ${MB(meminfo('MemAvailable'))} available, ${MB(meminfo('SwapTotal'))} swap`);
const steps = { build, itself };
if (!steps[step]) {
  console.error('ide-in-page: no step ' + step);
  process.exit(2);
}
process.exit(await steps[step](...args) ? 0 : 1);
