// What the SHELL commands of the QB64-PE IDE have in common in the page (shell.mjs) and in the frame of an IDE that was
// built from its own source, and those that the frame serves (docs/adr/1930-*.md). FS is the file system of the IDE that
// gives the command: the page's or the frame's.
//
// The page sends this file to the frame as text (tools/web-run/program.js), so it imports nothing.

// The IDE's text and paths are bytes; FS takes and gives names as text, and has them as UTF-8.
const decoder = new TextDecoder();
export const text = (path) => decoder.decode(FS.readFile(path));
export const exists = (path) => FS.analyzePath(path).exists;
const append = (path, more) => FS.writeFile(path, more, { flags: 'a' });
export const folder = (path) => path.replace(/\/[^/]*$/, '') || '/';
export function absolute(path, from = FS.cwd()) {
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
export function parse(line) {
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

export function print(command, output) {
  if (!command.out || command.out === '/dev/null')
    return;
  if (command.more)
    append(command.out, output);
  else
    FS.writeFile(command.out, output);
}

// make ... EXE=PATH: the path, or undefined
export function output({ args: [name, ...args], out }) {
  const exe = args.find((a) => a.startsWith('EXE='))?.slice(4).replaceAll('$$', '$').replaceAll('\\"', '"');
  return name === 'make' && exe && out ? absolute(exe) : undefined;
}

// What web_ide_source (insert.bas) left beside the log of a make: the folder, the program's path and its text
export function given(command) {
  const temp = folder(absolute(command.out));
  const [, where, name] = text(temp + '/web-ide.txt').split('\n').map((l) => l.replace(/\r$/, ''));
  return { temp, main: absolute(name || 'untitled.bas', absolute(where)), source: FS.readFile(temp + '/web-ide.bas') };
}

// After a build that failed, for web_ide_error& and web_ide_again& (insert.bas): an error with its line, or null, and
// whether the same text may give a program the next time
export function left(temp, error, again) {
  if (error)
    FS.writeFile(temp + '/web-ide.err', error.line + '\n' + error.what + '\n');
  if (again)
    FS.writeFile(temp + '/web-ide.again', '');
}

// xterm -e PROGRAM is the program: there is one terminal, the frame that shows a console program's text
export const program = ([name, ...args]) => (name === 'xterm' && args[0] === '-e' ? args.slice(1) : [name, ...args]);

// The program and every file it takes in with $INCLUDE, $EMBED or $EXEICON, as qbooster looks for them: from the
// folder of the file that names it, then from the program's (compiler/src/lexer.c, do_include). A file that
// is not there is qbooster's to report.
export function sources(main, source) {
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
export function firstError(messages, main, source) {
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

// The columns and rows of the IDE follow the size of its window, which the runtime gives it (docs/adr/1701-*.md), but not
// in its first seconds and not under a dialog: then the size is lost. So after each size this asks the IDE for a sign
// that it waits for a key in the editor (web_ide_open& in insert.bas), and when the grid has not followed by then, it
// gives the size once more: six times at most for each size of the page, with longer and longer pauses between. Only
// another size of the page begins the count again, so this ends whatever the IDE does.
//   const grid = new Grid();
//   grid.start();     // the IDE runs: its folder is the current one
//   grid.given();     // it has been given another size
//   grid.waits();     // the sign
export class Grid {
  #flag = '';
  #left = 0;
  #pause = 0;
  #timer = 0;

  start() {
    this.#flag = FS.cwd() + '/internal/temp/web-ide.grid';
    if (this.#left)
      this.#ask();
  }

  given() {
    this.#left = 6;
    this.#pause = 250;
    this.#ask();
  }

  #ask() {
    clearTimeout(this.#timer);
    this.#timer = setTimeout(() => this.#flag && FS.writeFile(this.#flag, ''), this.#pause);
  }

  waits() {
    const { told, w, h } = Module.qbrtState();
    // whole characters of 8 by 16 pixels
    if (!this.#left || told[0] - w >= 0 && told[0] - w < 8 && told[1] - h >= 0 && told[1] - h < 16)
      return;
    this.#left--;
    this.#pause *= 2;
    Module.qbrtResizeAgain();
    if (this.#left)
      this.#ask();
  }
}

// In the frame: the function that serves its commands. ask(request) sends a request to the page and gives its answer
// (inside.mjs has both forms). A command that nothing serves is -1 and has no effect.
export function inside(ask) {
  const programs = new Map();    // the page's number of each program that it built, by the path of its output file
  const grid = new Grid();

  async function make(command, exe) {
    // without the insertions the IDE leaves no text, and the page says why
    if (!exists(folder(absolute(command.out)) + '/web-ide.bas'))
      return (await ask({ build: '', files: {} })).status;
    const { temp, main, source } = given(command);
    const answer = await ask({ build: main, files: sources(main, source) });
    if (answer.status === 0) {
      programs.set(exe, answer.program);
      FS.writeFile(exe, 'Built by QBooster in the page around this IDE. The program itself is in the memory of the page.\n');
    }
    print(command, answer.text);
    left(temp, answer.error, answer.again);
    return answer.status;
  }

  function serve(line, nowait) {
    const { commands: [command], joined } = parse(line), [name, ...args] = command.args;
    if (joined !== '')
      return -1;
    const [path, ...rest] = program(command.args), exe = path && absolute(path);
    if (programs.has(exe) && exists(exe)) {
      const end = ask({ start: programs.get(exe), args: rest }).then((answer) => answer.status);
      return nowait ? 0 : end;
    }
    const made = output(command);
    if (made)
      return make(command, made);
    if (name === 'pwd') {
      print(command, FS.cwd() + '\n');
      grid.start();
    }
    if (name === 'command' && args[0] === '-v')
      return args[1] === 'xterm' ? 0 : 1;
    return name === 'pwd' || name === 'chmod' ? 0 : -1;
  }

  const shell = (line, nowait) => {
    const failed = (e) => {
      console.error(e);
      return -1;
    };
    try {
      if (line === 'web-ide-grid') {
        grid.waits();
        return 0;
      }
      const status = serve(line, nowait);
      return status instanceof Promise ? status.catch(failed) : status;
    } catch (e) {
      return failed(e);
    }
  };
  shell.resized = () => grid.given();
  return shell;
}
