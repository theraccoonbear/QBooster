// Serves the SHELL commands of the QB64-PE IDE in its browser build (docs/adr/1711-*.md): the runtime
// calls shell() for each (runtime/backends/browser/browser.js, opts.shell), page.js loads this file by
// config.js's shell. Run and Make build with the Builder of the run page (tools/web-run/build.mjs), and
// the program runs in its sandboxed frame. scripts/web-ide.sh puts this file in the page's web-ide/, beside
// run/, a run page. FS is the IDE's file system.
//
// window.qbrtIde is for the tests: commands, each command but those of insert.bas and its status, null until it
// has ended; times, of the last build and run in milliseconds from its make; builder; unsaved; inside, the state of
// inside.mjs for the last IDE that was built from its own source.
import { BuildError, Builder } from '../run/build.mjs';
import { Grid, absolute, exists, firstError, folder, given, left, output, parse, print, program, sources, text } from './commands.mjs';
import { Files } from './files.mjs';
import { Help } from './help.mjs';
import { Inside } from './inside.mjs';
import { Own } from './own.mjs';
import { Panel } from './panel.mjs';
import { Unsaved } from './unsaved.mjs';

const panel = new Panel((what) => {
  if (what === 'load')
    own.stop();
  else
    stopped = !builder.cancel();
});
const builder = new Builder({ onprogress: (step, done, total) => panel.progress(step, done, total) });
const unsaved = new Unsaved(panel);
const files = new Files(panel, unsaved);
const help = new Help(panel);
// before the runtime, which takes the keys
for (const type of ['keydown', 'pointerdown'])
  window.addEventListener(type, () => help.pressed(), true);
const own = new Own(panel, files);
const grid = new Grid();
let stopped = false;           // Stop was pressed while the IDE goes over the program, before it asks for a build
panel.device({
  open: (file) => files.open(file).catch((e) => panel.failed('Open from this device', e)),
  download: () => unsaved.download(),
  own: () => own.ask().catch((e) => panel.failed('IDE source', e)),
});
const page = window.qbrtIde = { commands: [], times: {}, builder, unsaved };
let pressed;                   // the last event that waited for the IDE when a build ended that can be tried again
const programs = new Map();    // what make built, by the path of its output file: { wasm, glue, own }, own for the IDE itself

// A file of this page's folder as text, for the IDE that is built from its own source
async function part(name) {
  for (const cache of ['default', 'reload'])
    try {
      const r = await fetch(new URL(name, import.meta.url), { cache, signal: AbortSignal.timeout(globalThis.qbrtPatience ?? 30000) });
      if (r.ok)
        return await r.text();
    } catch {
      // once more
    }
  throw new BuildError('download', `Cannot download ${name}, a part of this page. Check the connection and try again.`);
}

// find FOLDER [-mindepth 1] -maxdepth 1 -type f|d [-name PATTERN]: the paths, or null for another find
function find([where, ...tests]) {
  let type = '', pattern = /^/;
  for (let i = 0; i < tests.length; i += 2) {
    const [test, value] = [tests[i], tests[i + 1]];
    if (test === '-type' && (value === 'f' || value === 'd'))
      type = value;
    else if (test === '-name' && value !== undefined)
      pattern = new RegExp('^' + value.replace(/[.+^${}()|\\]/g, '\\$&').replace(/\*/g, '[^]*').replace(/\?/g, '[^]') + '$');
    else if (!((test === '-maxdepth' || test === '-mindepth') && value === '1'))
      return null;
  }
  if (!where || !type || !tests.includes('-maxdepth'))
    return null;
  if (!exists(where))
    return [];
  return FS.readdir(where).filter((name) => name !== '.' && name !== '..' && pattern.test(name))
    .map((name) => (where + '/' + name).replace(/\/\/+/g, '/'))
    .filter((path) => { const { mode } = FS.stat(path); return type === 'f' ? FS.isFile(mode) : FS.isDir(mode); });
}

// make ... EXE=PATH >> LOG: builds what web_ide_source (insert.bas) left beside the log. The output file
// is written only for a program that was built.
async function make(command, exe) {
  const { temp, main, source } = given(command);
  const start = performance.now();
  page.times = { start };
  for (const path of programs.keys())
    if (!exists(path))
      programs.delete(path);
  panel.building();
  let ide;
  try {
    const files = sources(main, source);
    if (Own.is(files)) {
      const [procedures, shell] = await Promise.all([part('insert.bas'), part('commands.mjs')]);
      ide = { shell, ...Own.build(main, files, procedures) };
    }
    if (stopped) {
      stopped = false;
      throw new BuildError('stopped', 'Stopped.');
    }
    if (ide?.turned)
      throw new BuildError('own', ide.turned);
    const { wasm, glue, ...built } = await builder.build(main, ide ? ide.files : files);
    page.times.built = performance.now() - start;
    page.built = built;
    programs.set(exe, { wasm, glue, own: ide && { shell: ide.shell, missing: ide.missing } });
    FS.writeFile(exe, 'Built by QBooster in this page. The program itself is in the memory of the page.\n');
    print(command, 'Built ' + exe + '\n');
    panel.idle();
    return 0;
  } catch (e) {
    panel.idle();
    if (!(e instanceof BuildError))
      console.error(e);
    if (ide && e.text)
      e.text = ide.lines(e.text);
    const message = e.message + (e.kind === 'memory' ? ' The IDE and your text are as they were. Close other pages and try again.' : '') + (e.text ? '\n\n' + e.text : '') + '\n';
    print(command, message);
    // the same text can give a program the next time, but not after an error in it or in the C made from it
    const again = !['program', 'c', 'link'].includes(e.kind);
    left(temp, e.kind === 'program' && firstError(e.text, main, source), again);
    if (again)
      pressed = Module.qbrtState().events.at(-1);
    // the IDE shows the program's own errors, and for the rest only that the build failed
    if (e.kind !== 'program' && e.kind !== 'stopped')
      panel.tell(message, 'log');
    return 2;
  }
}

// Starts a built program; its exit status when it has ended or was stopped
function launch(path, args) {
  const { wasm, glue, own: ide } = programs.get(path), { start } = page.times;
  const inside = ide && new Inside(builder, panel, { missing: ide.missing, own: Own.nested });
  page.inside = inside?.state;
  // the frame takes the module with it, and the IDE can start the program again
  return panel.run({ wasm: wasm.slice(), glue, args, ...(ide && { shell: ide.shell, files: own.install() }) }, {
    ...(ide && { ask: (request, answer) => inside.ask(request, answer) }),
    started: () => { page.times.started = performance.now() - start; },
    output: () => { page.times.output ??= performance.now() - start; },
  });
}

function serve(line, nowait) {
  const { commands, joined } = parse(line);
  const [command, second] = commands, [name, ...args] = command.args;
  if (name === 'find' && (joined === '' || joined === '|' && second.args.join() === 'sort')) {
    const paths = find(args);
    if (paths) {
      print(second ?? command, (second ? paths.sort() : paths).map((p) => p + '\n').join(''));
      return 0;
    }
  }
  if (joined !== '')
    return null;
  const [started, ...rest] = program(command.args), path = started && absolute(started);
  if (programs.has(path) && exists(path)) {
    const end = launch(path, rest);
    if (!nowait)
      return end;
    end.catch((e) => failed(line, e));
    return 0;
  }
  const exe = output(command);
  if (exe)
    return make(command, exe);
  // the IDE's first command, before it looks for a backup of its own
  if (name === 'pwd') {
    print(command, FS.cwd() + '\n');
    files.start();
    own.start();
    grid.start();
    panel.opens();
    return unsaved.start().then(() => 0);
  }
  if (name === 'command' && args[0] === '-v')
    return args[1] === 'xterm' ? 0 : 1;
  // the helper scripts beside the log: nothing in a page runs them
  if (name === 'chmod')
    return 0;
  // Help: the IDE looks for curl, then has it fetch a page of its wiki. With no answer it says in its help window
  // that the download failed
  if (name === 'curl' && args[0] === '--version')
    return 0;
  if (name === 'curl' && args.includes('-o') && args.indexOf('-o') < args.length - 2)
    return help.page(args.at(-1), absolute(args[args.indexOf('-o') + 1]));
  if (name === 'xdg-open' && /(^|\/)compilelog\.txt$/.test(args[0]) && exists(args[0])) {
    panel.log(text(args[0]));
    return 0;
  }
  return null;
}

function failed(line, e) {
  console.error(e);
  panel.failed(line, e);
  return -1;
}

export function shell(line, nowait) {
  // the IDE waits for a key in the editor, and the page has asked whether it does
  if (line === 'web-ide-grid') {
    grid.waits();
    return 0;
  }
  // insert.bas asks at each look for a key, until it is 0: whether the IDE has yet to read what was pressed before
  if (line === 'web-ide-keys')
    return Module.qbrtState().events.includes(pressed) ? 1 : 0;
  // and says after each change whether the text is saved, and after a save, in which file
  const none = /^web-ide-none(?:\n([^\n]*)\n([^\n]*))?$/.exec(line);
  if (none) {
    unsaved.none(none[2] && absolute(none[2], absolute(none[1])));
    panel.opened();
    panel.program(unsaved.name);
    return 0;
  }
  if (line.startsWith('web-ide-written ')) {
    unsaved.written(absolute(line.slice(16)));
    panel.program(unsaved.name);
    return 0;
  }
  const change = /^web-ide-unsaved ([1-9]\d*)\n([^\n]*)\n([^\n]*)$/.exec(line);
  if (change) {
    unsaved.keep(Number(change[1]), change[2], change[3]);
    panel.program(unsaved.name);
    return 0;
  }
  // where it is in the program, and whether it is to make it: 1 to stop there
  const pass = /^web-ide-pass (\d) (\d) (\d+)\n(.*)$/.exec(line);
  if (pass) {
    const [, run, turn, at, name] = pass;
    panel.checking(run === '1', name.split('/').pop() || 'untitled.bas', Number(at), turn === '2');
    // a number and no promise, for which the IDE would wait by a timer
    if (!stopped)
      return 0;
    stopped = false;
    pressed = Module.qbrtState().events.at(-1);
    panel.checked();
    return 1;
  }
  if (line === 'web-ide-passed') {
    stopped = false;
    panel.checked();
    return 0;
  }
  const asks = /^web-ide-wiki (-?\d+) (.*)$/.exec(line);
  if (asks) {
    help.asks(asks[1] !== '0', asks[2]);
    return 0;
  }
  if (line.startsWith('web-ide-recover '))
    return unsaved.recover(absolute(line.slice(16))).then(() => 0);
  // it is about to load a file of the device
  if (line.startsWith('web-ide-place ')) {
    const path = line.slice(14);
    try {
      files.place(path);
    } catch (e) {
      failed(line, e);
      return 0;
    }
    return panel.opening(path.split('/').pop()).then(() => 0);
  }
  const entry = { command: line, status: null };
  page.commands.push(entry);
  const end = (status) => (entry.status = status);
  try {
    const status = serve(line, nowait);
    if (status === null)
      panel.unknown(line);
    return status instanceof Promise ? status.catch((e) => failed(line, e)).then(end) : end(status ?? -1);
  } catch (e) {
    return end(failed(line, e));
  }
}

// The runtime has given the IDE another size for its window
shell.resized = () => grid.given();

// Files that another tab has changed too are not lost, and the IDE cannot know (docs/adr/1067-*.md)
export function otherTabs(copies, older) {
  if (older)
    panel.tell('Another tab with an older version of this page is open and can replace what is saved here: close that tab.');
  for (const { file, copy } of copies)
    panel.tell(`${file} was also saved in another tab. That version is kept as ${copy}.`);
}

// The last second of typing may not be stored yet (unsaved.mjs), and a built program is only in the page's memory
window.addEventListener('beforeunload', (e) => {
  if (window.qbrtPage.phase === 'running')
    e.preventDefault();
});
