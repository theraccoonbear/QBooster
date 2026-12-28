// The page around build.mjs: an editor, Run, Stop, the messages and the frame a program runs in
// (docs/adr/1731-*.md). window.qbrtRun reports what happens, for people and for tests:
// state: 'idle', 'building', 'running', 'ended', 'error' or 'unsupported'
// error: the kind of the last failure, else '': one of build.mjs, 'module' for a program the browser
//        cannot start, or 'crash' for one that stopped without ending
// times: milliseconds from the press of Run to the start of the program and to its first output
// built: what the last build() gave, without the module and the glue; builder: the Builder in use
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

  show({ ...given, wasm, glue }, start, 3);
}

// Starts a program (program.js says what it is made of) in a new frame. Sandboxed without
// allow-same-origin: the frame has an origin of its own, so the program reaches neither this page nor the
// storage and the cookies of this site.
function show(program, start, tries) {
  const f = frame = document.createElement('iframe');
  f.title = 'The running program';
  f.setAttribute('sandbox', 'allow-scripts');
  f.allow = 'autoplay; fullscreen; gamepad';
  f.src = 'program/index.html';
  const waits = () => frame === f && page.times.start === undefined;
  const failed = (text) => {
    close();
    fail('module', 'Internal error: the browser cannot run the compiled program.', text);
  };
  // What the frame says is only taken when it has the form that program.js gives it: a program that got
  // hold of the frame's script could send anything.
  const hear = (m) => {
    const text = typeof m?.text === 'string' ? m.text.slice(0, 10000) : null;
    if (m?.state === 'failed' && text !== null) {
      failed(text);
    } else if (waits()) {
      if (m?.state !== 'waiting')
        return;
      f.contentWindow.postMessage(program, '*', [program.wasm.buffer]);
      page.times.start = performance.now() - start;
      enter('running', 'Running');
      f.focus();
    } else if (m?.state === 'output') {
      page.times.output ??= performance.now() - start;
    } else if (m?.state === 'ended' && Number.isInteger(m.code)) {
      page.exitCode = m.code;
      enter('ended', m.code ? `The program ended with status ${m.code}` : 'The program ended');
      // its frame takes every key
      if (document.activeElement === f)
        run.focus();
    } else if (m?.state === 'crashed' && text !== null) {
      fail('crash', 'The program stopped by itself.', text);
    }
  };
  const listen = (e) => {
    if (frame !== f)
      window.removeEventListener('message', listen);
    else if (e.source === f.contentWindow)
      hear(e.data);
  };
  window.addEventListener('message', listen);
  f.addEventListener('load', () => setTimeout(() => waits() && failed('cannot load program/index.html or program/program.js'), 1000));
  // A stopped program that let nothing in may still run in the browser's process for such frames, and
  // this frame then waits behind it. The process ends when it has no frame: try again after a pause.
  setTimeout(() => {
    if (!waits())
      return;
    f.remove();
    setTimeout(() => {
      if (waits() && tries > 1)
        show(program, start, tries - 1);
      else if (waits())
        failed('its frame did not start');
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
