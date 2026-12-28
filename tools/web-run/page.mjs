// The page around build.mjs: an editor, Run, Stop, the messages and the frame a program runs in
// (docs/adr/1731-*.md). window.qbrtRun reports what happens, for people and for tests:
// state: 'idle', 'building', 'running', 'ended', 'error' or 'unsupported'
// error: the kind of the last failure, else '': one of build.mjs, 'module' for a program the browser
//        cannot start, or 'crash' for one that stopped without ending
// times: milliseconds from the press of Run to the start of the program and to its first output
// built: what the last build() gave, without the module; builder: the Builder in use
import { BuildError, Builder } from './build.mjs';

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
  stop.disabled = state !== 'building' && state !== 'running';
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
  frame?.remove();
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
  let wasm;
  try {
    ({ wasm, ...page.built } = await page.builder.build(main, files));
  } catch (e) {
    if (e.kind === 'stopped')
      enter('idle', 'Stopped');
    else if (e instanceof BuildError)
      fail(e.kind, e.message, e.text);
    else
      fail('tool', 'Internal error: ' + e);
    return;
  }

  show(wasm, given, start, 3);
}

// Starts the module in a new frame. Sandboxed without allow-same-origin: the frame has an origin of its
// own, so the program reaches neither this page nor the storage and the cookies of this site.
function show(wasm, given, start, tries) {
  const f = frame = document.createElement('iframe');
  f.title = 'The running program';
  f.setAttribute('sandbox', 'allow-scripts');
  f.allow = 'autoplay; fullscreen; gamepad';
  f.src = 'program/index.html';
  const tell = {
    waiting() {
      f.contentWindow.postMessage({ wasm, ...given }, '*', [wasm.buffer]);
      page.times.start = performance.now() - start;
      enter('running', 'Running');
      f.focus();
    },
    output() {
      page.times.output = performance.now() - start;
    },
    ended({ code }) {
      page.exitCode = code;
      enter('ended', code ? `The program ended with status ${code}` : 'The program ended');
      // its frame takes every key
      if (document.activeElement === f)
        run.focus();
    },
    crashed({ text }) {
      fail('crash', 'The program stopped by itself.', text);
    },
    failed({ text }) {
      close();
      fail('module', 'Internal error: the browser cannot run the compiled program.', text);
    },
  };
  const listen = (e) => {
    if (frame !== f)
      window.removeEventListener('message', listen);
    else if (e.source === f.contentWindow)
      tell[e.data.state]?.(e.data);
  };
  window.addEventListener('message', listen);
  const waits = () => frame === f && page.times.start === undefined;
  f.addEventListener('load', () => setTimeout(() => waits() && tell.failed({ text: 'cannot load program/index.html' }), 1000));
  // A stopped program that let nothing in may still run in the browser's process for such frames, and
  // this frame then waits behind it. The process ends when it has no frame: try again after a pause.
  setTimeout(() => {
    if (!waits())
      return;
    f.remove();
    setTimeout(() => {
      if (waits() && tries > 1)
        show(wasm, given, start, tries - 1);
      else if (waits())
        tell.failed({ text: 'its frame did not start' });
    }, 2000);
  }, 4000);
  screen.append(f);
}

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
