// Serves the SHELL commands of the QB64-PE IDE in its browser build (docs/adr/1711-*.md): the runtime
// calls shell() for each (runtime/backends/browser/browser.js, opts.shell), page.js loads this file by
// config.js's shell. Run and Make build with the Builder of the run page (tools/web-run/build.mjs), and
// the program runs in its sandboxed frame. scripts/web-ide.sh puts this file in the page's web-ide/, beside
// run/, a run page. FS is the IDE's file system.
//
// window.qbrtIde is for the tests: commands, each command but those of insert.bas and its status, null until it
// has ended; times, of the last build and run in milliseconds from its make; builder; unsaved.
import { BuildError, Builder } from '../run/build.mjs';
import { Files } from './files.mjs';
import { Help } from './help.mjs';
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
let stopped = false;           // Stop was pressed while the IDE goes over the program, before it asks for a build
panel.device({
  open: (file) => files.open(file).catch((e) => panel.failed('Open from this device', e)),
  download: () => unsaved.download(),
  own: () => own.ask().catch((e) => panel.failed('IDE source', e)),
});
const page = window.qbrtIde = { commands: [], times: {}, builder, unsaved };
let pressed;                   // the last event that waited for the IDE when a build ended that can be tried again
const programs = new Map();    // what make built, by the path of its output file: { wasm, glue, own }

// The IDE's text and paths are bytes; FS takes and gives names as text, and has them as UTF-8.
const decoder = new TextDecoder();
const text = (path) => decoder.decode(FS.readFile(path));
const exists = (path) => FS.analyzePath(path).exists;
// the press of F5 or F11, as an event that waits for the IDE: a key, by its place on a keyboard, down
const runs = (e) => e[0] === 1 && (e[1] === 0x3e || e[1] === 0x44) && e[2] === 1;
const append = (path, more) => FS.writeFile(path, more, { flags: 'a' });
const folder = (path) => path.replace(/\/[^/]*$/, '') || '/';
function absolute(path, from = FS.cwd()) {
  const names = [];
  for (const name of (path.startsWith('/') ? path : from + '/' + path).split('/'))
    if (name === '..')
      names.pop();
    else if (name && name !== '.')
      names.push(name);
  return '/' + names.join('/');
}

// A command line as sh reads it: { args, out, more } for each command in it. out is the file standard
// output goes to, more true for >>; joined has what stands between the commands: |, ;, && and the like.
function parse(line) {
  const commands = [{ args: [] }], joined = [];
  const token = /\s*(?:(\d*)(>>?)(&\d)?|([|;&<()]+)|((?:'[^']*'|"(?:\\[^]|[^"\\])*"|\\[^]|[^\s'"\\|;&<>()])+))/gy;
  let target = null;
  for (let m; (m = token.exec(line));) {
    const [, fd, to, dup, join, word] = m, last = commands.at(-1);
    if (word !== undefined) {
      const plain = word.replace(/'([^']*)'|"((?:\\[^]|[^"\\])*)"|\\([^])/g,
        (_, single, double, one) => single ?? double?.replace(/\\(["$`\\])/g, '$1') ?? one);
      if (target)
        target(plain);
      else
        last.args.push(plain);
      target = null;
    } else if (join) {
      joined.push(join);
      commands.push({ args: [] });
    } else if (!dup) {
      target = (path) => { if (fd === '' || fd === '1') Object.assign(last, { out: path, more: to === '>>' }); };
    }
  }
  return { commands, joined: joined.join(' ') };
}

function print(command, output) {
  if (!command.out || command.out === '/dev/null')
    return;
  if (command.more)
    append(command.out, output);
  else
    FS.writeFile(command.out, output);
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

// The program and every file it takes in with $INCLUDE, $EMBED or $EXEICON, as qbooster looks for them: from the
// folder of the file that names it, then from the program's (compiler/src/lexer.c, do_include). A file that
// is not there is qbooster's to report.
function sources(main, source) {
  const files = { [main]: source }, todo = [main];
  for (let path; (path = todo.pop());)
    for (const [, kind, name] of decoder.decode(files[path]).matchAll(/\$(INCLUDE|EMBED|EXEICON)\s*:\s*'([^'\r\n]*)'/gi)) {
      const found = [folder(path), folder(main)].map((from) => absolute(name.replaceAll('\\', '/'), from))
        .find((p) => exists(p) && FS.isFile(FS.stat(p).mode));
      if (!found || files[found])
        continue;
      files[found] = FS.readFile(found);
      if (kind.toUpperCase() === 'INCLUDE')
        todo.push(found);
    }
  return files;
}

// The first error in what qbooster prints, for the IDE: the line in the program, and the message. An error
// in an included file has the line of the program's $INCLUDE, or 0, which is no line for the IDE, when
// another included file has it.
function firstError(messages, main, source) {
  const m = /^(.*?):(\d+): error: (.*)$/m.exec(messages);
  if (!m)
    return null;
  const [, file, line, what] = m;
  if (file === main)
    return { line: Number(line), what };
  const name = file.replace(/.*\//, '');
  const at = decoder.decode(source).split('\n').findIndex((l) => {
    const include = /\$INCLUDE\s*:\s*'([^']*)'/i.exec(l);
    return include && include[1].replace(/.*[\\/]/, '') === name;
  });
  return { line: at + 1, what: `${what} (line ${line} of the included file ${name})` };
}

// make ... EXE=PATH >> LOG: builds what web_ide_source (insert.bas) left beside the log. The output file
// is written only for a program that was built.
async function make(command, exe) {
  const temp = folder(absolute(command.out));
  const [, where, name] = text(temp + '/web-ide.txt').split('\n').map((l) => l.replace(/\r$/, ''));
  const main = absolute(name || 'untitled.bas', absolute(where)), source = FS.readFile(temp + '/web-ide.bas');
  const start = performance.now();
  page.times = { start };
  for (const path of programs.keys())
    if (!exists(path))
      programs.delete(path);
  panel.building();
  try {
    if (stopped) {
      stopped = false;
      throw new BuildError('stopped', 'Stopped.');
    }
    const given = sources(main, source), ide = Own.is(given);
    const { wasm, glue, ...built } = await builder.build(main, ide ? Own.build(main, given) : given);
    page.times.built = performance.now() - start;
    page.built = built;
    programs.set(exe, { wasm, glue, own: ide });
    FS.writeFile(exe, 'Built by QBooster in this page. The program itself is in the memory of the page.\n');
    print(command, 'Built ' + exe + '\n');
    panel.idle();
    return 0;
  } catch (e) {
    if (!(e instanceof BuildError))
      console.error(e);
    const message = e.message + (e.kind === 'memory' ? ' The IDE and your text are as they were. Close other pages and try again.' : '') + (e.text ? '\n\n' + e.text : '') + '\n';
    print(command, message);
    const error = e.kind === 'program' && firstError(e.text, main, source);
    if (error)
      FS.writeFile(temp + '/web-ide.err', error.line + '\n' + error.what + '\n');
    // the same text can give a program the next time, but not after an error in it or in the C made from it
    if (!['program', 'c', 'link'].includes(e.kind)) {
      FS.writeFile(temp + '/web-ide.again', '');
      pressed = Module.qbrtState().events.at(-1);
    }
    // the IDE shows the program's own errors, and for the rest only that the build failed
    if (e.kind === 'program' || e.kind === 'stopped')
      panel.idle();
    else
      panel.show(message);
    return 2;
  }
}

// Starts a built program; its exit status when it has ended or was stopped
function launch(path, args) {
  const { wasm, glue, own: ide } = programs.get(path), { start } = page.times;
  // the frame takes the module with it, and the IDE can start the program again
  return panel.run({ wasm: wasm.slice(), glue, args, commands: ide, files: ide ? own.install() : undefined }, {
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
  // the one terminal there is: the frame shows a console program's text
  const [program, ...given] = name === 'xterm' && args[0] === '-e' ? args.slice(1) : command.args;
  const path = program && absolute(program);
  if (programs.has(path) && exists(path)) {
    const end = launch(path, given);
    if (!nowait)
      return end;
    end.catch((e) => failed(line, e));
    return 0;
  }
  const exe = args.find((a) => a.startsWith('EXE='))?.slice(4).replaceAll('$$', '$').replaceAll('\\"', '"');
  if (name === 'make' && exe && command.out)
    return make(command, absolute(exe));
  // the IDE's first command, before it looks for a backup of its own
  if (name === 'pwd') {
    print(command, FS.cwd() + '\n');
    files.start();
    own.start();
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
    panel.show(text(args[0]));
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
    // or whether it will, once it has read the keys that wait
    panel.checking(run === '1' || Module.qbrtState().events.some(runs), name.split('/').pop() || 'untitled.bas', Number(at), turn === '2');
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
