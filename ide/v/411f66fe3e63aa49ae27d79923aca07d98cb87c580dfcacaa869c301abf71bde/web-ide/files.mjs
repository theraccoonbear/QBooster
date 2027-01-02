// Opens a file of the person's device in the IDE (docs/adr/1916-*.md). panel.mjs has the button, shell.mjs calls this
// for the commands of insert.bas. FS is the IDE's file system. scripts/web-ide-files-test.mjs tests it without a
// browser.
//
//   const files = new Files(panel, unsaved);
//   files.start();                 // the IDE runs: its folder is the current one
//   await files.open(file);        // a File: the IDE is told, and asks about unsaved text before it takes it
//   files.place(path);             // it takes it now: the copy is made
//   files.give(path, data, more);  // the same for a file that the page itself has got (own.mjs); null: the one that is there;
//                                  // more: [path, data] of others that are written with it, or not at all
//   files.put(path, data);         // writes one at once, and keeps another one of that name
//
// The copy is made as late as that because the answer to the IDE's question can be a save to the same name, and
// because nothing is to be changed when the answer is Cancel.

// The IDE takes about eight times this in memory. The largest file of its own source has 1.2 MB
const LIMIT = 2e6;
const LONGEST = 255;       // bytes of a name, as in the write-back of the kept files

// A program in the binary form of QuickBASIC 4.5, QBX or VBDOS, by the marks that BinaryFormatCheck of the IDE goes by.
// The IDE does not load it, as the converter is not in this build
const binary = (data) => data[0] === 0xfc && [0, 2, 8].includes(data[1]) && data.includes(0);
const bytesOf = (text) => new TextEncoder().encode(text).length;
const last = (path) => path.split('/').pop();
const equal = (a, b) => a.length === b.length && a.every((byte, i) => byte === b[i]);

// The first characters of a text that have so many bytes at most, whole ones
function cut(text, most) {
  let size = 0, end = 0;
  for (const c of text) {
    size += bytesOf(c);
    if (size > most)
      break;
    end += c.length;
  }
  return text.slice(0, end);
}

// A name in two parts, of which the second is the extension with its dot
function parts(name) {
  const dot = name.lastIndexOf('.');
  return dot > 0 ? [name.slice(0, dot), cut(name.slice(dot), 200)] : [name, ''];
}

function named(name, tail = '') {
  const [first, extension] = parts(name), end = tail + extension;
  return cut(first, LONGEST - bytesOf(end)) + end;
}

// The name of a file of the device as one of the IDE's: without a path and without characters that nobody sees
export function clean(name) {
  const end = name.replace(/[\p{Cc}\p{Cf}\p{Cs}\p{Zl}\p{Zp}\u{fffd}]/gu, '').split(/[\/\\]/).pop().trim();
  return /^\.{0,2}$/.test(end) ? 'untitled.bas' : named(end);
}

export class Files {
  #panel;
  #unsaved;
  #flag = '';                // the file by which the IDE knows that there is one to open, with its path
  #waiting = new Map();      // the files to write, [path, data] of each, by the path of the one to open, of these two:
  #asked = '';               // the one that the IDE has taken last, and may be asking about
  #newest = '';
  #told = '';                // that the IDE opens a file later, while that is so

  constructor(panel, unsaved) {
    this.#panel = panel;
    this.#unsaved = unsaved;
  }

  start() {
    this.#flag = FS.cwd() + '/internal/temp/web-ide.open';
  }

  async open(file) {
    const name = clean(file.name);
    if (file.size > LIMIT)
      return this.#panel.tell(`${name} is too large: it has ${file.size.toLocaleString('en')} bytes, and this page opens files of up to ${LIMIT.toLocaleString('en')}.`);
    let data;
    try {
      data = new Uint8Array(await file.arrayBuffer());
    } catch (e) {
      return this.#panel.tell(`The browser could not read ${name}: ${e?.message || e}`);
    }
    if (!data.length)
      return this.#panel.tell(`${name} is empty.`);
    if (binary(data))
      return this.#panel.tell(`${name} is a program in the binary form of an old QuickBASIC, which the IDE cannot read here. Save it as text in QuickBASIC first.`);
    if (window.qbrtPage.phase !== 'running')
      return this.#panel.tell('The IDE has ended. Reload the page to open a file.');
    let path = (Module.qbrtState().storage?.dirs[0] ?? '/home/web_user') + '/' + name;
    if (FS.analyzePath(path).exists && !FS.isFile(FS.stat(path).mode)) {
      const folder = path;
      path = this.#beside(path);
      this.#panel.tell(`${folder} is a folder here. The file gets the name ${path}.`);
    }
    this.give(path, data);
  }

  give(path, data, more = []) {
    this.#untell();
    const files = data ? [...more, [path, data]] : more;
    const taken = !FS.analyzePath(this.#flag).exists, instead = !taken && this.#newest !== path ? this.#newest : '';
    if (taken)
      this.#asked = this.#newest;
    this.#newest = path;
    for (const other of this.#waiting.keys())
      if (other !== this.#asked)
        this.#waiting.delete(other);
    this.#waiting.set(path, files);
    FS.writeFile(this.#flag, path + '\n');
    this.#look(path, files, instead);
  }

  // The IDE looks for the file while it waits for a key in the editor, and not in a menu or a window of its own. After
  // Cancel at its question the page is not told, and the message goes with the next build
  #look(path, files, instead) {
    setTimeout(() => {
      if (this.#newest !== path || this.#waiting.get(path) !== files || !FS.analyzePath(this.#flag).exists)
        return;
      if (this.#panel.busy)
        this.#look(path, files, instead);
      else
        this.#panel.tell(this.#told = `The IDE opens ${last(path)} when its menu or window is closed${instead && `, and not ${last(instead)}`}.`, 'build');
    }, 1500);
  }

  #untell() {
    if (this.#told)
      this.#panel.withdraw(this.#told);
    this.#told = '';
  }

  // A file of this name with other content is kept beside it, as when two tabs have changed one (docs/adr/1067-*.md)
  place(path) {
    this.#untell();
    const files = this.#waiting.get(path) ?? [];
    this.#waiting.delete(path);
    for (const [name, data] of files)
      this.put(name, data);
  }

  put(path, data) {
    if (FS.analyzePath(path).exists) {
      if (FS.isFile(FS.stat(path).mode) && equal(FS.readFile(path), data))
        return;
      const copy = this.#beside(path);
      FS.rename(path, copy);
      this.#unsaved.moved(path, copy);
      this.#panel.tell(`There was another ${path} here. It is kept as ${copy}.`);
    }
    FS.writeFile(path, data);
    this.#unsaved.placed(path);
  }

  #beside(path) {
    const at = path.lastIndexOf('/') + 1;
    for (let n = 1; ; n++) {
      const copy = path.slice(0, at) + named(path.slice(at), '-copy' + n);
      if (!FS.analyzePath(copy).exists)
        return copy;
    }
  }
}
