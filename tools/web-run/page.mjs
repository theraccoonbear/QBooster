// The page around build.mjs: an editor, Run, Stop, the messages and the frame a program runs in
// (docs/adr/1731-*.md). window.qbrtRun reports what happens, for people and for tests:
// state: 'idle', 'building', 'running', 'ended', 'error' or 'unsupported'
// error: the kind of the last failure, else '': one of build.mjs, 'module' for a program the browser
//        cannot start, or 'crash' for one that stopped without ending
// times: milliseconds from the press of Run to the start of the program and to its first output
// built: what the last build() gave, without the module and the glue; builder: the Builder in use
import { BuildError, Builder } from './build.mjs';
import { ProgramFrame, keepVisible } from './frame.mjs';

const at = (id) => document.getElementById(id);
const run = at('run'), stop = at('stop'), source = at('source'), screen = at('screen');
const page = window.qbrtRun = { state: 'idle', error: '', exitCode: null, times: {}, built: null, build, Builder, builder: null };
let frame = null;

const MB = (bytes) => (bytes / 1e6).toFixed(0);
const STEPS = {
  download: (done, total) => `Loading the compiler: ${MB(done)} of ${MB(total)} MB`,
  translate: () => 'Translating',
  compile: (done, total) => (total > 1 ? `Compiling: ${done} of ${total} parts` : 'Compiling'),
  link: () => 'Linking',
};
page.builder = new Builder({ onprogress: (step, done, total) => say(STEPS[step](done, total)) });

function say(text) {
  at('status').textContent = text;
}

function enter(state, text) {
  page.state = state;
  // on a phone the running program has the page (index.html)
  document.body.classList.toggle('playing', state === 'running');
  // also after an end: only the frame itself says that its program ended
  stop.disabled = state !== 'building' && !frame;
  run.disabled = state === 'building' || state === 'unsupported';
  say(text);
}

function fail(kind, message, text = '') {
  page.error = kind;
  at('error').textContent = message + (text && '\n\n' + text);
  at('error').hidden = false;
  enter('error', 'Not running');
}

function close() {
  frame?.close();
  frame = null;
}

// Builds and runs a program: main and files as for Builder.build; given has the program's args and
// files (program.js).
async function build(main, files, given = {}) {
  if (page.state === 'building')
    return;
  close();
  Object.assign(page, { error: '', exitCode: null, times: {}, built: null });
  at('error').hidden = true;
  const start = performance.now();
  enter('building', 'Starting');
  let wasm, glue;
  try {
    ({ wasm, glue, ...page.built } = await page.builder.build(main, files));
  } catch (e) {
    if (e.kind === 'stopped')
      enter('idle', 'Stopped');
    else if (e instanceof BuildError)
      fail(e.kind, e.message, e.text);
    else
      fail('tool', 'Internal error: ' + e);
    return;
  }

  frame = new ProgramFrame(screen, { ...given, wasm, glue }, {
    started() {
      page.times.start = performance.now() - start;
      enter('running', 'Running');
    },
    output() {
      page.times.output ??= performance.now() - start;
    },
    leave: () => stop.focus(),
    ended(code) {
      page.exitCode = code;
      enter('ended', code ? `The program ended with status ${code}` : 'The program ended');
      // its frame takes every key
      if (frame.focused)
        run.focus();
    },
    crashed(text) {
      fail('crash', 'The program stopped by itself.', text);
    },
    failed(text, loading) {
      frame = null;
      if (loading)
        fail('download', text);
      else
        fail('module', 'Internal error: the browser cannot run the compiled program.', text);
    },
  });
}

keepVisible(document.body);
// While a phone's keyboard covers a part of the page, for which keepVisible has made it smaller, the focus stays in the
// editor: a program with a mistake is mended there. Else a tap could bring a keyboard that was put away
at('bar').addEventListener('mousedown', (e) => document.body.style.position && e.preventDefault());
run.addEventListener('click', () => build('program.bas', { 'program.bas': source.value }));
stop.addEventListener('click', () => {
  if (!page.builder.cancel()) {
    close();
    enter('idle', 'Stopped');
  }
});

if (typeof WebAssembly !== 'object' || typeof WebAssembly.Suspending !== 'function' || typeof WebAssembly.promising !== 'function') {
  at('error').textContent = 'This browser cannot run programs here: it does not have JavaScript Promise Integration (JSPI) for WebAssembly. Chrome and Edge have it from version 137, Firefox from 153 and Safari from 27.';
  at('error').hidden = false;
  enter('unsupported', 'Not supported by this browser');
}
