// The checks of the page that compiles and runs BASIC (scripts/web-run.sh, docs/adr/1731-*.md), in
// headless Chrome. Called by scripts/web-run-test.sh.
//
// usage: node scripts/web-run-test.mjs --chrome BIN --url URL [--shots DIR] [NAME...]
//   URL serves build/web-run; NAME: only these checks (default: all). DIR gets a screenshot of the
//   graphics program.
// Prints one line per check, and at the end the times of the first check; exits 0 when all pass.
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Browser, sleep, until } from './web-cdp.mjs';

const opt = {}, names = [];
for (let i = 2; i < process.argv.length; i++) {
  if (process.argv[i].startsWith('--'))
    opt[process.argv[i].slice(2)] = process.argv[++i];
  else
    names.push(process.argv[i]);
}
if (!opt.chrome || !opt.url) {
  console.error('usage: web-run-test.mjs --chrome BIN --url URL [--shots DIR] [NAME...]');
  process.exit(2);
}

// Runs in the page before its scripts. __runs: the tool of each run a worker is given, for clang with
// the name of its input; __alter(message) can change one.
const WATCH = `window.__runs = [];
  { const post = Worker.prototype.postMessage;
    Worker.prototype.postMessage = function (m, ...rest) {
      if (m.tool) {
        __runs.push(m.tool + (m.tool === 'clang' ? ' ' + m.args.at(-1).replace(/.*\\//, '') : ''));
        window.__alter?.(m);
      }
      return post.call(this, m, ...rest);
    };
  }`;

let failures = [];
const expect = (what, got, want) => {
  const ok = want instanceof RegExp ? want.test(got) : want === got;
  if (!ok)
    failures.push(`${what}: got ${JSON.stringify(got)?.slice(0, 600)}, expected ${want instanceof RegExp ? want : JSON.stringify(want)}`);
  return ok;
};

// A tab with the page
class Tab {
  static async open(browser, init = '') {
    const t = new Tab();
    t.frames = [];
    t.log = [];
    browser.log = (line) => t.log.push(line);
    t.page = await browser.page(opt.url, WATCH + init);
    t.page.on((m) => {
      // the program's frame has the only opaque origin
      if (m.method === 'Runtime.executionContextCreated' && m.params.context.origin === '://')
        t.frames.push(m.params.context.id);
    });
    await until('the page', () => t.page.eval('!!window.qbrtRun?.builder && document.readyState === "complete"'));
    return t;
  }

  state() {
    return this.page.eval('({ state: qbrtRun.state, error: qbrtRun.error, code: qbrtRun.exitCode, times: qbrtRun.times, built: qbrtRun.built, status: document.getElementById("status").textContent, message: document.getElementById("error").hidden ? "" : document.getElementById("error").textContent, frames: document.querySelectorAll("iframe").length, run: !document.getElementById("run").disabled, stop: !document.getElementById("stop").disabled })');
  }

  async click(id) {
    const [x, y] = await this.page.eval(`(() => { const r = document.getElementById("${id}").getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    await this.page.mouse('mousePressed', x, y, 'left');
    await this.page.mouse('mouseReleased', x, y, 'left');
  }

  // types a program over the one in the editor, or puts a long one there, and presses Run
  async start(source) {
    if (source.length > 5000) {
      await this.page.eval(`document.getElementById("source").value = ${JSON.stringify(source)}; 1`);
      return this.click('run');
    }
    await this.page.eval('document.getElementById("source").select()');
    await this.click('source');
    await this.page.key('keyDown', 'KeyA', 'a', 2, { commands: ['selectAll'] });
    await this.page.key('keyUp', 'KeyA', 'a', 2);
    await this.page.send('Input.insertText', { text: source });
    expect('the editor\'s text', await this.page.eval('document.getElementById("source").value'), source);
    await this.click('run');
  }

  async wait(...states) {
    await until(`the state ${states.join(' or ')} (it is ${JSON.stringify(await this.state()).slice(0, 700)})`,
      () => this.page.eval(`${JSON.stringify(states)}.includes(qbrtRun.state)`), 120000);
    return this.state();
  }

  async run(source) {
    await this.start(source);
    return this.wait('ended', 'error');
  }

  // an expression in the program's frame
  async inFrame(expression) {
    const r = await this.page.send('Runtime.evaluate', { expression, contextId: this.frames.at(-1), awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails)
      throw new Error('in the frame: ' + (r.exceptionDetails.exception?.description || r.exceptionDetails.text));
    return r.result.value;
  }

  output() {
    return this.inFrame('qbrtPage.output');
  }

  async works(after) {
    const s = await this.run('$CONSOLE:ONLY\nPRINT "again"; 6 * 7\nSYSTEM\n');
    expect('a run after ' + after, s.state + ' ' + s.message, 'ended ');
    if (s.state === 'ended')
      expect('its output', await this.output(), 'again 42 \n');
  }

  // answers requests for a URL that ends with a name: with a status, or with other bytes
  async answer(name, responseCode, change) {
    await this.page.send('Fetch.enable', { patterns: [{ urlPattern: '*' + name, requestStage: 'Response' }] });
    this.page.on(async (m) => {
      if (m.method !== 'Fetch.requestPaused')
        return;
      const { requestId, responseHeaders } = m.params;
      if (!change)
        return this.page.send('Fetch.fulfillRequest', { requestId, responseCode, body: '' });
      const { body } = await this.page.send('Fetch.getResponseBody', { requestId });
      return this.page.send('Fetch.fulfillRequest', { requestId, responseCode, responseHeaders, body: change(Buffer.from(body, 'base64')).toString('base64') });
    });
  }
}

// A program that qbooster writes in parts (docs/adr/1309-*.md): about 40 lines of C for each line here
const PARTS = (changed = 'x = 0') => {
  let s = '$CONSOLE:ONLY\nDEFLNG A-Z\nDIM SHARED a(100)\n';
  for (let i = 0; i < 400; i++)
    s += `CALL p${i}\n`;
  s += 'PRINT a(1); a(7)\nSYSTEM\n';
  for (let i = 0; i < 400; i++) {
    s += `SUB p${i}\n`;
    for (let k = 0; k < 12; k++)
      s += `FOR i = ${k} TO 50: a(i) = (a(i) * 3 + a(i + ${k}) + ${i}) MOD 1009: NEXT\n`;
    s += `${i === 200 ? changed : 'x = 0'}\nEND SUB\n`;
  }
  return s;
};
const main = 'program.bas';

const checks = {
  // A console program, twice, and one with an exit status; the first is a conformance case, whose
  // expected output qb64pe gave and a normal build gives.
  async console(t) {
    const cold = await t.run('$CONSOLE:ONLY\nPRINT "Hello from BASIC"\nSYSTEM\n');
    expect('hello', [cold.state, cold.error, cold.code, cold.message, cold.status].join('|'), 'ended||0||The program ended');
    expect('its output', await t.output(), 'Hello from BASIC\n');
    expect('its tools', (await t.page.eval('__runs')).join(), 'qbooster,clang program.c,wasm-ld');
    const warm = await t.run('$CONSOLE:ONLY\nPRINT "Hello from BASIC"; 2\nSYSTEM\n');
    expect('the output of the second run', await t.output(), 'Hello from BASIC 2 \n');
    const again = await t.run('$CONSOLE:ONLY\nPRINT "Hello from BASIC"; 2\nSYSTEM\n');
    expect('parts compiled for the same program', again.built.compiled.length, 0);
    expect('the output of the third run', await t.output(), 'Hello from BASIC 2 \n');
    const s = await t.run(readFileSync('conformance/strings.bas', 'utf8'));
    expect('conformance/strings.bas', s.state, 'ended');
    expect('its output', await t.output(), readFileSync('conformance/expected/strings.txt', 'utf8'));
    const code = await t.run('$CONSOLE:ONLY\nPRINT "x"\nSYSTEM 3\n');
    expect('SYSTEM 3', code.code + ' ' + code.status, '3 The program ended with status 3');
    const ms = (s) => `${Math.round(s.times.output)} ms (${Object.entries(s.built.ms).map(([k, v]) => k + ' ' + Math.round(v)).join(', ')})`;
    return `first output after Run: cold ${ms(cold)}; a changed program ${ms(warm)}; unchanged ${ms(again)}`;
  },

  async graphics(t) {
    await t.start('SCREEN 13\nLINE (0, 0)-(159, 199), 4, BF\nLINE (160, 0)-(319, 199), 2, BF\nDO: _LIMIT 30: LOOP\n');
    await t.wait('running', 'error');
    await until('drawn pixels', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() > 2'));
    const px = await t.inFrame(`(() => { const c = document.getElementById('canvas'), g = c.getContext('2d');
      return [c.width, c.height, ...[[80, 100], [240, 100]].map(([x, y]) => [...g.getImageData(x * c.width / 320, y * c.height / 200, 1, 1).data].join())].join(' '); })()`);
    expect('the canvas and a pixel of each half', px, '320 200 170,0,0,255 0,170,0,255');
    const shot = await t.page.send('Page.captureScreenshot', { format: 'png' });
    if (opt.shots)
      writeFileSync(join(opt.shots, 'web-run.png'), Buffer.from(shot.data, 'base64'));
    // and on the page itself, where the frame shows it
    const seen = await t.page.eval(`new Promise((done) => { const im = new Image(); im.onload = () => {
      const r = document.querySelector('iframe').getBoundingClientRect(), c = document.createElement('canvas'); c.width = im.width; c.height = im.height;
      const g = c.getContext('2d'); g.drawImage(im, 0, 0);
      done([-40, 40].map((dx) => [...g.getImageData(r.x + r.width / 2 + dx, r.y + r.height / 2, 1, 1).data].join()).join(' ')); };
      im.src = 'data:image/png;base64,${shot.data}'; })`);
    expect('the two halves on the page', seen, '170,0,0,255 0,170,0,255');
    expect('the sound output after a click on Run', await t.inFrame('Module.qbrtState().audio?.state ?? "none"'), /^(running|none)$/);
  },

  // Keys go to the program without a click on it, and the editor does not get them.
  async keyboard(t) {
    const source = 'SCREEN 13\nLINE (0, 0)-(319, 199), 4, BF\nDO: _LIMIT 60: LOOP UNTIL INKEY$ = "g"\nLINE (0, 0)-(319, 199), 2, BF\nDO: _LIMIT 60: LOOP UNTIL INKEY$ = CHR$(27)\nSYSTEM\n';
    await t.start(source);
    await t.wait('running', 'error');
    const pixel = () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.frames() ? [...document.getElementById("canvas").getContext("2d").getImageData(9, 9, 1, 1).data].join() : ""');
    await until('red', async () => await pixel() === '170,0,0,255');
    await t.page.key('keyDown', 'KeyG', 'g');
    await t.page.key('keyUp', 'KeyG', 'g');
    await until('green after the key G', async () => await pixel() === '0,170,0,255');
    await t.page.key('keyDown', 'Escape', 'Escape');
    await t.page.key('keyUp', 'Escape', 'Escape');
    expect('after Escape', (await t.wait('ended', 'error')).state, 'ended');
    expect('the editor', await t.page.eval('document.getElementById("source").value'), source);
    expect('the focus after the end', await t.page.eval('document.activeElement.id'), 'run');
  },

  async basicerror(t) {
    const s = await t.run('PRINT "one"\nPRINT "two"\nx$ = 5\n');
    expect('a program with an error', [s.state, s.error, s.frames, s.run, s.stop].join(), 'error,program,0,true,false');
    expect('the message', s.message, /^The program has an error\.\n\nprogram\.bas:3: error: type mismatch: assigning a number to a string$/);
    await t.works('a BASIC error');
    expect('the old message', (await t.state()).message, '');
  },

  // C that clang rejects does not come from qbooster, so the tests put it there, in a part of a program
  // in parts.
  async cerror(t) {
    await t.page.eval('window.__alter = (m) => { for (const f in m.files) if (m.tool === "clang" && f.endsWith("program.2.c")) m.files[f] = new TextEncoder().encode("int broken(void) { return nothing; }\\n"); }; 1');
    const s = await t.run(PARTS());
    expect('a part that clang rejects', [s.state, s.error, s.frames].join(), 'error,c,0');
    expect('the message', s.message, /^Internal error: the C compiler rejected program\.2\.c, a part of the C[^]*program\.2\.c:1:\d+: error: use of undeclared identifier 'nothing'/);
    await t.page.eval('window.__alter = null; 1');
    await t.works('a C error');
  },

  async linkerror(t) {
    await t.page.eval('window.__alter = (m) => { if (m.tool === "clang") m.files["/w/program.c"] = new TextEncoder().encode(new TextDecoder().decode(m.files["/w/program.c"]) + "int gone(void);\\n__attribute__((used)) int there(void) { return gone(); }\\n"); }; 1');
    const s = await t.run('PRINT 1\n');
    expect('a program that does not link', [s.state, s.error].join(), 'error,link');
    expect('the message', s.message, /^Internal error: the program could not be linked\.[^]*undefined symbol: gone/);
    await t.page.eval('window.__alter = null; 1');
    await t.works('a link error');
  },

  // A module that the browser cannot start, and a tool that ends abnormally
  async abnormal(t) {
    await t.page.eval('window.__alter = (m) => { if (m.tool === "clang") m.args = null; }; 1');
    const s = await t.run('PRINT 1\n');
    expect('a tool that ends abnormally', [s.state, s.error].join(), 'error,tool');
    expect('the message', s.message, /^Internal error: the C compiler ended abnormally \(program\.c\)\./);
    await t.page.eval('window.__alter = null; { const build = qbrtRun.builder.build; qbrtRun.builder.build = async function (...a) { const r = await build.apply(this, a); r.wasm = r.wasm.slice(0, 5000); return r; }; } 1');
    const m = await t.run('PRINT 2\n');
    expect('a module that is no module', [m.state, m.error, m.frames].join(), 'error,module,0');
    expect('the message', m.message, /^Internal error: the browser cannot run the compiled program\.\n\n.*WebAssembly/);
    await t.page.eval('delete qbrtRun.builder.build; 1');
    await t.works('a module that is no module');
  },

  async crash(t) {
    const s = await t.run('$CONSOLE:ONLY\nPRINT "before"\nPRINT f(1)\nFUNCTION f (n)\nf = 1 + f(n + 1)\nEND FUNCTION\n');
    expect('endless recursion', [s.state, s.error, s.frames].join(), 'error,crash,1');
    expect('the message', s.message, /^The program stopped by itself\.\n\n\S/);
    expect('the output before it', await t.output(), 'before\n');
    await t.works('a crash');
  },

  async time(t) {
    await t.page.eval('window.__kept = qbrtRun.builder; qbrtRun.builder = new qbrtRun.Builder({ seconds: 0.3 }); __kept.build(' + JSON.stringify(main) + ', { ' + JSON.stringify(main) + ': "PRINT 1" }).then(() => 1)');
    const s = await t.run(PARTS());
    expect('a tool over the time limit', [s.state, s.error].join(), 'error,time');
    expect('the message', s.message, /^(The C compiler|QBooster) was stopped after 0\.3 seconds/);
    await t.page.eval('qbrtRun.builder = __kept; 1');
    await t.works('the time limit');
  },

  // Chrome gives no module more than 32 MB here: enough for a small program, not for a large one
  async memory(t) {
    const s = await t.run(PARTS());
    expect('a tool without memory', [s.state, s.error].join(), 'error,memory');
    expect('the message', s.message, /^(The C compiler|QBooster) ran out of memory/);
    expect('the page after it', [s.run, s.stop].join(), 'true,false');
    const again = await t.run('x$ = 5\n');
    expect('a build after it', again.message, /program\.bas:1: error: type mismatch/);
  },

  async missing(t) {
    await t.answer('/lib/libqbrt.a', 404);
    const s = await t.run('PRINT 1\n');
    expect('a file that is not there', [s.state, s.error].join(), 'error,download');
    expect('the message', s.message, 'Cannot download kit/lib/libqbrt.a: the server answered 404.');
    await t.page.send('Fetch.disable');
    await t.works('a download that failed');
  },

  async wronghash(t) {
    await t.answer('/clang/llvm.core2.wasm', 200, (b) => {
      b[b.length >> 1] ^= 1;
      return b;
    });
    const s = await t.run('PRINT 1\n');
    expect('a changed file', [s.state, s.error].join(), 'error,download');
    expect('the message', s.message, /^clang\/llvm\.core2\.wasm is not the file this page was made with: its checksum differs\./);
    await t.page.send('Fetch.disable');
    await t.works('a download with a wrong checksum');
  },

  async noworker(t) {
    await t.answer('/worker.mjs', 404);
    const s = await t.run('PRINT 1\n');
    expect('no worker', [s.state, s.error].join(), 'error,download');
    expect('the message', s.message, /^The worker that runs the compiler did not start: /);
    await t.page.send('Fetch.disable');
    await t.works('a worker that did not start');
  },

  async noframe(t) {
    for (const [path, message] of [['/program/index.html', /cannot load program\/index\.html/], ['/program/page.js', /cannot load http\S*page\.js/], ['/program/jspi/program.js', /cannot load http\S*jspi\/program\.js/]]) {
      await t.answer(path, 404);
      const s = await t.run('PRINT 1\n');
      expect(path + ' missing', [s.state, s.error, s.frames].join(), 'error,module,0');
      expect('the message', s.message, message);
      await t.page.send('Fetch.disable');
      t.page.handlers.pop();
    }
    await t.works('a frame that did not load');
  },

  async nojspi(t) {
    const s = await t.state();
    expect('a browser without JSPI', [s.state, s.run, s.stop].join(), 'unsupported,false,false');
    expect('the message', s.message, /^This browser cannot run programs here: it does not have JavaScript Promise Integration \(JSPI\)/);
    await t.click('run');
    await sleep(200);
    expect('after a click on Run', (await t.state()).state + (await t.page.eval('__runs.length')), 'unsupported0');
  },

  async stopbuild(t) {
    await t.start(PARTS());
    await until('a compile', () => t.page.eval('__runs.some((r) => r.startsWith("clang"))'));
    const s = await t.state();
    expect('during a build', [s.state, s.run, s.stop].join(), 'building,false,true');
    expect('the status', s.status, /^Compiling: \d+ of \d+ parts$/);
    await t.click('stop');
    const stopped = await t.wait('idle', 'running', 'ended', 'error');
    expect('after Stop', [stopped.state, stopped.status, stopped.message, stopped.run, stopped.stop].join(), 'idle,Stopped,,true,false');
    await t.works('a stopped build');
    // the first run of a page, stopped while it downloads
    await t.page.eval('qbrtRun.builder = new qbrtRun.Builder({ onprogress: (step) => { if (step === "download") document.getElementById("stop").click(); } }); 1');
    await t.start('PRINT 1\n');
    expect('after Stop during the download', (await t.wait('idle', 'running', 'ended', 'error')).state, 'idle');
    await t.page.eval('qbrtRun.builder = new qbrtRun.Builder(); 1');
    await t.works('a stopped download');
  },

  // Loops that never wait: qbooster --watchdog lets the page's Stop in
  async stoprun(t) {
    for (const [what, source] of [['DO', 'DO\nLOOP\n'], ['GOTO', 'a:\nGOTO a\n'], ['FOR', '$CONSOLE:ONLY\nFOR i&& = 1 TO 100000000000\nNEXT\n']]) {
      await t.start(source);
      const s = await t.wait('running', 'error');
      expect(what + ' running', [s.state, s.stop].join(), 'running,true');
      await sleep(500); // the loop has begun
      expect('its state', (await t.state()).state, 'running');
      await t.click('stop');
      const stopped = await t.wait('idle');
      expect('after Stop', [stopped.status, stopped.frames, stopped.run, stopped.stop].join(), 'Stopped,0,true,false');
    }
    await t.works('Stop');
    // Run while a program runs starts the new one
    await t.start('DO\nLOOP\n');
    await t.wait('running');
    await t.works('Run during a run');
    expect('frames', (await t.state()).frames, 1);
  },

  // A loop that lets nothing in (docs/adr/1062-*.md, RESUME). With a process for the frame, which a
  // browser with site isolation gives it, the page still works.
  async stopstuck(t) {
    await t.start('ON ERROR GOTO h\nERROR 5\nEND\nh:\nRESUME\n');
    await t.wait('running', 'error');
    await sleep(500);
    await t.click('stop');
    expect('after Stop', (await t.wait('idle')).status, 'Stopped');
    const s = await t.run('$CONSOLE:ONLY\nPRINT 1\nSYSTEM\n');
    expect('a run after it', s.state + s.code, 'ended0');
  },

  // What a program could do if it broke out of WebAssembly: nothing of this page or its site
  async isolation(t) {
    await t.page.eval('localStorage.setItem("k", "v"); document.cookie = "c=1"; 1');
    await t.start('DO: _LIMIT 30: LOOP\n');
    await t.wait('running');
    await until('the program', () => t.inFrame('typeof qbrtPage === "object" && qbrtPage.phase === "running"'));
    expect('the origin', await t.inFrame('self.origin'), 'null');
    for (const [what, js] of [['the page', 'parent.document.title'], ['its state', 'parent.qbrtRun'], ['storage', 'localStorage.length'], ['cookies', 'document.cookie'],
      ['databases', 'indexedDB.open("x")'], ['leaving the page', 'top.location = "about:blank"']])
      expect(what, await t.inFrame(`(() => { try { ${js}; return 'allowed'; } catch (e) { return e.name; } })()`), 'SecurityError');
    expect('a window', await t.inFrame('String(window.open("about:blank"))'), 'null');
    expect('a file of the site', await t.inFrame('fetch(new URL("../index.html", location.href)).then(() => "allowed", (e) => e.name)'), 'TypeError');
    // messages from elsewhere than the frame change nothing
    await t.page.eval('window.postMessage({ state: "ended", code: 9 }, "*"); 1');
    await sleep(200);
    expect('the state after a message of another window', (await t.state()).state, 'running');
  },

  // The parts of a program are compiled in two workers while the page stays responsive, and after a
  // change only the changed part is compiled.
  async parts(t) {
    await t.page.eval('window.__gap = 0; { let last = performance.now(); setInterval(() => { const now = performance.now(); if (qbrtRun.state === "building") __gap = Math.max(__gap, now - last); last = now; }, 10); } 1');
    const clang = async () => (await t.page.eval('__runs.splice(0)')).filter((r) => r.startsWith('clang')).map((r) => r.slice(6)).sort();
    const all = await t.run(PARTS());
    const first = await clang();
    expect('a program in parts', [all.state, all.built?.parts > 2, all.built?.parts === first.length].join(), 'ended,true,true');
    const output = await t.output();
    expect('its output', output, /^ \d+  \d+ \n$/);
    const gap = await t.page.eval('__gap');
    expect(`the page's longest pause during the build, ${Math.round(gap)} ms, is under 1 s`, gap < 1000, true);
    const same = await t.run(PARTS());
    expect('the same program', [same.state, (await clang()).length].join(), 'ended,0');
    const changed = await t.run(PARTS('a(7) = a(7) + 1'));
    const names = await clang();
    expect('one procedure changed', [changed.state, names.length, first.includes(names[0])].join(), 'ended,1,true');
    expect('its output differs', await t.output() !== output, true);
    return `${first.length} parts in ${Math.round(all.built.ms.compile)} ms, one again in ${Math.round(changed.built.ms.compile)} ms; longest pause of the page ${Math.round(gap)} ms`;
  },

  // apps/deepcable from its source, with its own test hooks: the frames and the trace must be those of
  // the qb64pe build, which a normal build gives too (scripts/oracle-programs.sh).
  async deepcable(t) {
    const dir = 'conformance/oracle-programs/deepcable/', keys = readFileSync(dir + 'deep.keys.txt', 'utf8');
    const want = readFileSync(dir + 'expected/main.txt', 'utf8').split('\n').map((l) => /^([0-9a-f]{64}) \d+ (deep-\S+)$/.exec(l)).filter(Boolean).map((m) => m[2] + ' ' + m[1]).sort();
    await t.page.eval(`qbrtRun.build('deepcable.bas', { 'deepcable.bas': ${JSON.stringify(readFileSync('apps/deepcable/deepcable.bas', 'utf8'))} },
      { args: ['--seed', '7', '--script', 'deep.keys.txt'], files: { '/app/deep.keys.txt': ${JSON.stringify(keys)} } }); 1`);
    const s = await t.wait('ended', 'error');
    expect('deepcable', [s.state, s.message, s.code].join(), 'ended,,0');
    const made = await t.inFrame(`FS.readdir('/app').filter((n) => n.startsWith('deep-')).map((n) => [n, btoa(Array.from(FS.readFile('/app/' + n), (b) => String.fromCharCode(b)).join(''))])`);
    const got = made.map(([n, b]) => n + ' ' + createHash('sha256').update(Buffer.from(b, 'base64')).digest('hex')).sort();
    expect('the number of files', want.length > 10, true);
    expect('its files', got.join('\n'), want.join('\n'));
    return `${got.length} files as qb64pe's; first output after ${Math.round(s.times.output)} ms`;
  },
};
const NOJSPI = 'delete WebAssembly.Suspending; delete WebAssembly.promising;';
const chromes = { memory: ['--js-flags=--wasm-max-mem-pages=512'], stopstuck: ['--site-per-process'] };

let failed = 0;
for (const name of names.length ? names : Object.keys(checks)) {
  if (!checks[name]) {
    console.error('web-run-test: no check ' + name);
    process.exit(2);
  }
  const start = Date.now();
  let browser, tab, note = '';
  failures = [];
  try {
    browser = await Browser.launch(opt.chrome, { args: chromes[name] ?? [] });
    tab = await Tab.open(browser, name === 'nojspi' ? NOJSPI : '');
    // a page that hangs answers nothing
    const late = sleep(240000).then(() => { throw new Error('no result after 240 s'); });
    late.catch(() => {});
    note = await Promise.race([checks[name](tab), late]) ?? '';
  } catch (e) {
    failures.push(e.stack);
  } finally {
    await browser?.close();
  }
  console.log(`web-run-test ${name}: ${failures.length ? 'FAIL' : 'ok'} (${((Date.now() - start) / 1000).toFixed(1)} s)${note && ': ' + note}`);
  if (failures.length) {
    failed++;
    for (const f of failures)
      console.log('  ' + f);
    for (const l of (tab?.log ?? []).slice(-10))
      console.log('  log: ' + l.slice(0, 300));
  }
}
console.log(`web-run-test: ${failed ? failed + ' failed' : 'all passed'}`);
process.exit(failed ? 1 : 0);
