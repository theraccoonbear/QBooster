// Opens a file of the person's device in the IDE (docs/adr/1916-*.md). panel.mjs has the button, shell.mjs calls this
// for the commands of insert.bas. FS is the IDE's file system. scripts/web-ide-files-test.mjs tests it without a
// browser.
//
//   const files = new Files(panel, unsaved);
//   files.start();                 // the IDE runs: its folder is the current one
//   await files.open(file);        // a File: the IDE is told, and asks about unsaved text before it takes it
//   files.place(path);             // it takes it now: the copy is made
//
// The copy is made as late as that because the answer to the IDE's question can be a save to the same name, and
// because nothing is to be changed when the answer is Cancel.

// The IDE takes about eight times this in memory. The largest file of its own source has 1.2 MB
const LIMIT = 2e6;
const LONGEST = 255;       // bytes of a name, as in the write-back of the kept files

const bytesOf = (text) => new TextEncoder().encode(text).length;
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
  const last = name.replace(/[\p{Cc}\p{Cf}\p{Cs}\p{Zl}\p{Zp}\u{fffd}]/gu, '').split(/[\/\\]/).pop().trim();
  return /^\.{0,2}$/.test(last) ? 'untitled.bas' : named(last);
}

export class Files {
  #panel;
  #unsaved;
  #flag = '';                // the file by which the IDE knows that there is one to open, with its path
  #waiting = new Map();      // the bytes by path: of the one that the IDE asks about, and of a later one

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
      return this.#panel.tell(`${name} is too large: it has ${(file.size / 1e6).toFixed(1)} MB, and this page opens files of up to ${LIMIT / 1e6} MB.`);
    let data;
    try {
      data = new Uint8Array(await file.arrayBuffer());
    } catch (e) {
      return this.#panel.tell(`The browser could not read ${name}: ${e?.message || e}`);
    }
    if (!data.length)
      return this.#panel.tell(`${name} is empty.`);
    if (window.qbrtPage.phase !== 'running')
      return this.#panel.tell('The IDE has ended. Reload the page to open a file.');
    const path = (Module.qbrtState().storage?.dirs[0] ?? '/home/web_user') + '/' + name;
    this.#waiting.delete(path);
    this.#waiting.set(path, data);
    if (this.#waiting.size > 2)
      this.#waiting.delete(this.#waiting.keys().next().value);
    FS.writeFile(this.#flag, path + '\n');
    this.#look(name, data);
  }

  // The IDE looks for the file while it waits for a key in the editor, and not in a menu or a window of its own
  #look(name, data) {
    setTimeout(() => {
      if (![...this.#waiting.values()].includes(data) || !FS.analyzePath(this.#flag).exists)
        return;
      if (this.#panel.busy)
        this.#look(name, data);
      else
        this.#panel.tell(`The IDE opens ${name} when its menu or window is closed.`);
    }, 1500);
  }

  // A file of this name with other content is kept beside it, as when two tabs have changed one (docs/adr/1067-*.md)
  place(path) {
    const data = this.#waiting.get(path);
    if (!data)
      return;
    this.#waiting.delete(path);
    if (FS.analyzePath(path).exists) {
      if (FS.isFile(FS.stat(path).mode) && equal(FS.readFile(path), data))
        return;
      const copy = this.#beside(path);
      FS.rename(path, copy);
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
