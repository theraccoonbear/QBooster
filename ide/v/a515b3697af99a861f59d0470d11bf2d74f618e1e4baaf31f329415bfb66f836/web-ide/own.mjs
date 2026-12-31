// The source of the IDE itself, for a person who wants to change it and to run the IDE that comes out (docs/adr/1929-*.md).
// It is not on this site: the page fetches it, only when asked to, from where the project publishes it. panel.mjs has
// the button, shell.mjs builds and starts what is in the folder. FS is the IDE's file system.
// scripts/web-ide-own-test.mjs tests it without a browser.
//
//   const own = new Own(panel, files);
//   own.start();                  // the IDE runs, and has changed nothing of its own files yet
//   await own.ask();              // the button: opens the source, or a box that says what comes from where
//   own.stop();                   // Stop while it loads; true when there was something to stop
//   Own.is(files);                // whether a program, the first of its files, is this source and not another one in the folder
//   Own.build(main, files);       // the files for a build of it, with the stand-ins
//   own.install();                // the files that the IDE which was built finds beside it
import { FILES } from './own-files.mjs';
import { STANDINS, replacer } from './standins.mjs';

// The commit of the version 4.5.0 (docs/adr/1711-*.md, 7), so the answer for a file is always the same one.
// window.qbrtOwnSource: another one, for the tests
const HOST = 'https://raw.githubusercontent.com/QB64-Phoenix-Edition/QB64pe/c8c207fd4553d3bb262eb5f4fcd6327fdaeafd6b/source/';
const MAIN = 'qb64pe.bas', IDE = 'ide/ide_methods.bas', PLACE = '/qb64pe-4.5.0/source/';
const AT_ONCE = 6;
const NAMES = Object.keys(FILES);
const sizeOf = (names) => names.reduce((sum, name) => sum + FILES[name][0], 0);
const mb = (bytes) => (bytes / 1e6).toFixed(1);

const folder = () => (Module.qbrtState().storage?.dirs[0] ?? '/home/web_user') + PLACE;
const hex = async (data) => Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', data)), (b) => b.toString(16).padStart(2, '0')).join('');
const original = async (name, data) => data.length === FILES[name][0] && await hex(data) === FILES[name][1];
const files = (n) => (n === 1 ? '1 file' : n + ' files');
const some = (names) => names.slice(0, 3).join(', ') + (names.length > 3 ? ' and ' + (names.length - 3) + ' more' : '');

export class Own {
  #panel;
  #files;
  #close = null;         // takes the box away
  #loading = null;       // the AbortController of a load
  #asking = false;       // while the sums of the files are made
  #failed = '';          // what was told about the load before
  #config = null;

  constructor(panel, files) {
    this.#panel = panel;
    this.#files = files;
  }

  start() {
    this.#config = FS.readFile(FS.cwd() + '/settings/config.ini');
  }

  // By what it takes in, as it may have another name
  static is(files) {
    return Object.keys(files)[0].startsWith(folder()) && !!files[folder() + IDE];
  }

  // In what is built, never in the person's files. A byte is a character on the way, and no line moves
  static build(main, given) {
    const replace = replacer(STANDINS), decoder = new TextDecoder('utf-16le');
    const text = (data) => decoder.decode(Uint16Array.from(data));
    return Object.fromEntries(Object.entries(given).map(([path, data]) => {
      if (!/\.(bas|bi|bm)$/i.test(path))
        return [path, data];
      // the procedure that stands for a statement
      const end = path === main ? '\nSUB web_ide_nothing\nEND SUB\n' : '';
      return [path, Uint8Array.from(replace(text(data)).text + end, (c) => c.charCodeAt(0))];
    }));
  }

  // The files of the install that this site has published with the IDE, as they were when the page started. The IDE has
  // its first command, pwd, write a file, and opens it: a frame has no commands, so the file is there
  install() {
    const root = FS.cwd(), found = { '/app/internal/temp/root.txt': '/app\n', '/app/settings/config.ini': this.#config };
    const add = (path) => {
      for (const name of FS.readdir(root + path).filter((n) => n !== '.' && n !== '..'))
        if (FS.isDir(FS.stat(root + path + '/' + name).mode))
          add(path + '/' + name);
        else
          found['/app' + path + '/' + name] = FS.readFile(root + path + '/' + name);
    };
    add('/internal/support');
    add('/internal/c');
    return found;
  }

  async ask() {
    if (this.#loading || this.#asking)
      return;
    this.#asking = true;
    try {
      await this.#ask();
    } finally {
      this.#asking = false;
    }
  }

  async #ask() {
    this.#close?.();
    const missing = [], edited = [];
    for (const name of NAMES) {
      const path = folder() + name;
      if (!FS.analyzePath(path).exists)
        missing.push(name);
      else if (!await original(name, FS.readFile(path)))
        edited.push(name);
    }
    if (!missing.length && !edited.length)
      return this.#open();
    const from = (names) => `${files(names.length)}, ${mb(sizeOf(names))} MB`;
    const text = ['This is the source of the IDE itself, QB64-PE 4.5.0. Change it if you like and press F5: the IDE that you have built then runs in this page.'];
    if (edited.length)
      text.push(`You have changed ${files(edited.length)}: ${some(edited)}.`);
    text.push((missing.length
      ? `Load fetches ${from(missing)}${missing.length === NAMES.length ? ' (0.5 MB as they are sent)' : edited.length ? ', and leaves what you have changed' : ''}`
      : `Load the originals fetches ${from(edited)}, and keeps each of yours beside it, as NAME-copy1.bas`) +
      `. They come from ${new URL(HOST).host}, where the QB64-PE project publishes them; this site has no copy. The request says nothing about you or your programs. That server sees what every site sees: your network address, the name of this site, and which browser you have, with its languages. The files stay in this browser, in ${folder()}`);
    text.push(`QBooster does not know ${STANDINS.length} words and forms of this source yet, for a window that changes its size, for the network and for colours among others. In what it builds, it puts something simple in the place of each, so what runs is not quite the unchanged program. The files stay as they were loaded.`);
    text.push('From F5 it takes about half a minute on a desktop computer, and the browser needs up to 2.5 GB of memory: a phone may not have it. The IDE that you have built cannot run programs itself.');
    const buttons = {}, press = (action) => () => { this.#close?.(); action().catch((e) => this.#panel.failed("The IDE's source", e)); };
    if (!missing.length)
      buttons.Open = press(async () => this.#open());
    buttons[missing.length ? 'Load' : 'Load the originals'] = press(() => this.#load(missing.length ? missing : edited, !missing.length));
    this.#close = this.#panel.offer(text.join('\n\n'), buttons, () => { this.#close = null; }, true);
  }

  stop() {
    this.#loading?.abort();
    return this.#loading !== null;
  }

  // instead: they take the place of files that the person has changed. Then the IDE asks about unsaved text first, and
  // with Cancel all of them stay as they were
  async #load(names, instead) {
    if (this.#loading)
      return;
    const stop = this.#loading = new AbortController(), queue = names.slice(), got = new Map();
    const say = () => this.#panel.loading(`Loading the IDE's source: ${got.size} of ${files(names.length)}`);
    let failed = '';
    if (this.#failed)
      this.#panel.withdraw(this.#failed);
    this.#failed = '';
    say();
    await Promise.all(Array.from({ length: AT_ONCE }, async () => {
      for (let name; !stop.signal.aborted && (name = queue.shift());)
        try {
          got.set(name, await this.#fetch(name, stop.signal));
          if (!stop.signal.aborted)
            say();
        } catch (e) {
          if (!stop.signal.aborted)
            failed = e.message;
          stop.abort();
        }
    }));
    this.#loading = null;
    this.#panel.loaded();
    // all or nothing
    if (failed)
      this.#panel.tell(this.#failed = `${failed} The IDE's source was not loaded, and nothing was changed.`);
    if (stop.signal.aborted)
      return;
    const given = [...got].sort(([a], [b]) => (a === MAIN) - (b === MAIN)).map(([name, data]) => [folder() + name, data]);
    if (instead)
      return this.#open(given);
    for (const [path, data] of given) {
      FS.mkdirTree(path.replace(/\/[^/]*$/, ''));
      this.#files.put(path, data);
    }
    this.#open();
  }

  #open(given = []) {
    if (window.qbrtPage.phase !== 'running')
      return this.#panel.tell("The IDE has ended. Reload the page to open its source.");
    this.#files.give(folder() + MAIN, null, given);
  }

  // Without cookies, and without the address of this page. The browser still names the site, as with every request to
  // another one
  async #fetch(name, stopped) {
    const host = globalThis.qbrtOwnSource ?? HOST, patience = globalThis.qbrtPatience ?? 30000;
    let why;
    for (const cache of ['default', 'reload']) {
      const late = AbortSignal.timeout(patience);
      try {
        const r = await fetch(host + name, { credentials: 'omit', referrerPolicy: 'no-referrer', redirect: 'error', cache, signal: AbortSignal.any([stopped, late]) });
        if (!r.ok)
          throw new Error(`the server answered ${r.status}`);
        const data = new Uint8Array(await r.arrayBuffer());
        if (await original(name, data))
          return data;
        why = `${name} is not the file of QB64-PE 4.5.0: its checksum differs.`;
      } catch (e) {
        stopped.throwIfAborted();
        why = `Cannot download ${name}: ${late.aborted ? `not all of it came in ${Math.round(patience / 1000)} seconds` : e instanceof TypeError ? 'the connection failed' : e.message}.`;
      }
    }
    throw new Error(why);
  }
}
