// Keeps the text of the editor that is not saved to a file, and gives it back to the IDE at the next visit
// (docs/adr/1762-*.md). shell.mjs calls it for the commands that insert.bas adds to the IDE. FS is the IDE's
// file system.
//
//   const unsaved = new Unsaved(panel);
//   await unsaved.start();             // before the IDE looks for its own backup
//   unsaved.keep(position, folder, name); unsaved.forget();
//   await unsaved.recover(file);       // the answer to the IDE's question was Yes
//   unsaved.idle                       // for the tests: nothing waits to be stored
//
// The IDE has the whole text in settings/undo.bin after each change, one entry for each. The page keeps the
// entry that is on the screen, and puts it back as the only one, with the empty file settings/autosave.bin by
// which the IDE knows that there is a backup. The records are in a database of this page's address in the
// browser, one for each tab, and leave it only by the person's own Download.
const FORMAT = 'QB64-PE 4.5.0, an entry of undo.bin';
const EVERY = 1000;        // ms between two writes while the text changes
const LIVED = 10000;       // ms after a recovery until it counts as one that worked
const TRIES = 2;           // recoveries in a row that did not, after which the IDE does not get the text again

// of the database, of the locks and in sessionStorage; beside the saved files' database (docs/adr/1067-*.md)
const place = 'qbooster:' + new URL('.', location.href).pathname + ':unsaved';

// The text of an entry, its lines ended by line feeds, or null when it is not a whole entry. All numbers have
// 4 bytes: the length of what is between the first and the last, which has it too; 7 of the screen, the cursor
// and the selection; how many lines; the current line, and where it is in the text; how many bookmarks, 2 for
// each; the length of the text; and each line between its length and its length.
function plain(entry) {
  const view = new DataView(entry.buffer, entry.byteOffset, entry.length), end = entry.length - 4;
  const number = (at) => (at >= 0 && at + 4 <= entry.length ? view.getInt32(at, true) : -1);
  const marks = number(44), first = 52 + 8 * marks;
  if (marks < 0 || end - first < 8 || number(0) !== entry.length - 8 || number(end) !== entry.length - 8 || number(first - 4) !== end - first)
    return null;
  const text = new Uint8Array(end - first);
  let size = 0, lines = 0;
  for (let at = first; at < end; lines++) {
    const n = number(at);
    if (n < 0 || at + n + 8 > end || number(at + 4 + n) !== n)
      return null;
    text.set(entry.subarray(at + 4, at + 4 + n), size);
    size += n;
    text[size++] = 10;
    at += n + 8;
  }
  return number(32) === lines ? text.slice(0, size) : null;
}

// Whether this tab has the record from now on: until it is gone, however that happens, no other tab gets it
const hold = (id) => new Promise((done, failed) => {
  navigator.locks.request(place + ' ' + id, { ifAvailable: true }, (lock) => {
    done(lock !== null);
    return lock && new Promise(() => {});
  }).catch(failed);
});

export class Unsaved {
  #panel;
  #root = '';          // the IDE's folder
  #db = null;
  #id = crypto.randomUUID();
  #offered = null;     // the record that the IDE asks about
  #now = null;         // what is to be kept: { path, name, entry }
  #stored = false;     // there is a record of this tab
  #changed = false;    // it is not what #now says
  #busy = false;
  #timer = 0;
  #tries = 0;
  #told = false;

  constructor(panel) {
    this.#panel = panel;
    const leaving = () => {
      this.#lived();
      this.#store();
    };
    document.addEventListener('visibilitychange', () => document.visibilityState === 'hidden' && leaving());
    window.addEventListener('pagehide', leaving);
  }

  get idle() {
    return !this.#changed && !this.#busy;
  }

  async start() {
    if (this.#root)
      return;
    this.#root = FS.cwd();
    try {
      const mine = sessionStorage.getItem(place), records = (await this.#ask('readonly', (store) => store.getAll()))
        .filter((r) => r.text instanceof Uint8Array)
        .sort((a, b) => (b.id === mine) - (a.id === mine) || b.time - a.time);
      let lost = null;
      for (const r of records) {
        const good = r.format === FORMAT && r.entry instanceof Uint8Array && plain(r.entry) && !(r.tries >= TRIES);
        if (!good && lost || !await hold(r.id))
          continue;
        if (good) {
          this.#offered = r;
          this.#id = r.id;
          this.#stored = true;
          break;
        }
        lost = r;
      }
      if (!this.#offered)
        await hold(this.#id);
      sessionStorage.setItem(place, this.#id);
      if (lost)
        this.#lost(lost);
    } catch (e) {
      // the page says so when there is a text to keep
      console.error('unsaved text of an earlier visit is not offered: ' + (e.message || e));
      this.#offered = null;
    }
    if (this.#offered) {
      const { entry } = this.#offered, file = new Uint8Array(12 + entry.length);
      // the oldest and the newest entry are at 13, counted from 1
      file.set([13, 0, 0, 0, 13]);
      file.set(entry, 12);
      // the current line is the first, whatever the record says
      file.set([1, 0, 0, 0, 1, 0, 0, 0], 12 + 36);
      FS.writeFile(this.#root + '/settings/undo.bin', file);
      FS.writeFile(this.#root + '/settings/autosave.bin', '');
    }
  }

  // The answer is Yes. The IDE gets the folder and the name in this file; without a name it asks for one before
  // it saves. The try is counted before the IDE has the text, in case that is what ends the page
  async recover(file) {
    const { path, name } = this.#offered;
    this.#tries = (this.#offered.tries || 0) + 1;
    try {
      await this.#ask('readwrite', (store) => store.put({ ...this.#offered, tries: this.#tries }));
    } catch (e) {
      console.error('the recovery is not counted: ' + (e.message || e));
    }
    // both come from the browser's storage: only a folder that is there, and a name without a path
    const there = /^\//.test(path) && !/[\0-\x1f\u{fffd}]|\/\.\.?(\/|$)|^\/+(dev|proc)(\/|$)/u.test(path) && FS.analyzePath(path).exists && FS.isDir(FS.stat(path).mode);
    const named = there && /^[^\0-\x1f\/\\\u{fffd}]+$/u.test(name) && !/^\.\.?$/.test(name);
    FS.writeFile(file, (there ? path : '') + '\n' + (named ? name : '') + '\n');
  }

  // After each change: position is where undo.bin has the text of the screen, counted from 1. It is copied here,
  // as the IDE can write over it later
  keep(position, path, name) {
    const file = FS.open(this.#root + '/settings/undo.bin', 'r');
    try {
      const size = new Uint8Array(4);
      FS.read(file, size, 0, 4, position - 1);
      const entry = new Uint8Array(new DataView(size.buffer).getInt32(0, true) + 8);
      FS.read(file, entry, 0, entry.length, position - 1);
      this.#now = { path, name, entry };
    } finally {
      FS.close(file);
    }
    this.#changed = true;
    if (this.#offered) {
      this.#offered = null;
      setTimeout(() => this.#lived(), LIVED);
    }
    this.#timer ||= setTimeout(() => this.#store(), EVERY);
  }

  // Saved, closed, or the answer was No
  forget() {
    this.#offered = this.#now = null;
    this.#tries = 0;
    this.#changed = this.#stored || this.#busy;
    this.#store();
  }

  // The page has lived with the recovered text
  #lived() {
    if (this.#tries && this.#now) {
      this.#tries = 0;
      this.#changed = true;
      this.#timer ||= setTimeout(() => this.#store(), EVERY);
    }
  }

  async #store() {
    clearTimeout(this.#timer);
    this.#timer = 0;
    if (this.#busy)
      return;
    this.#busy = true;
    while (this.#changed) {
      this.#changed = false;
      const now = this.#now;
      try {
        if (now) {
          const text = plain(now.entry);
          if (!text)
            throw new Error('the backup of the IDE is not as expected');
          await this.#ask('readwrite', (store) => store.put({ id: this.#id, format: FORMAT, time: Date.now(), tries: this.#tries, ...now, text }));
        } else {
          await this.#ask('readwrite', (store) => store.delete(this.#id));
        }
        this.#stored = !!now;
      } catch (e) {
        console.error('unsaved text is not kept: ' + (e.message || e));
        if (now && !this.#told) {
          this.#told = true;
          this.#panel.tell('This browser does not let the page keep text that is not saved: a reload or a crash of the page loses it. Save your program to a file.\n' + (e.message || e));
        }
      }
    }
    this.#busy = false;
  }

  // A text that the IDE does not get: it is in another format than this version's, or the page ended twice with it
  #lost({ id, name, text }) {
    this.#panel.offer(`An unsaved program of an earlier visit${name ? ', ' + name + ',' : ''} could not be recovered in the IDE, so the page started without it. It stays in this browser until you delete it.`, {
      Download: () => {
        const url = URL.createObjectURL(new Blob([text], { type: 'application/octet-stream' }));
        Object.assign(document.createElement('a'), { href: url, download: name || 'untitled.bas' }).click();
        setTimeout(() => URL.revokeObjectURL(url), 60000);
      },
      Delete: () => {
        this.#ask('readwrite', (store) => store.delete(id)).then(() => this.#panel.idle(), (e) => this.#panel.tell('The program is not deleted: ' + (e.message || e)));
      },
    });
  }

  async #ask(mode, request) {
    this.#db ??= await new Promise((done, failed) => {
      const open = indexedDB.open(place);
      open.onupgradeneeded = () => open.result.createObjectStore('texts', { keyPath: 'id' });
      open.onsuccess = () => done(open.result);
      open.onerror = () => failed(open.error);
    });
    // the browser can take the connection away; the next write makes another
    this.#db.onclose = () => { this.#db = null; };
    return new Promise((done, failed) => {
      const all = this.#db.transaction('texts', mode), asked = request(all.objectStore('texts'));
      all.oncomplete = () => done(asked.result);
      all.onabort = () => failed(all.error ?? new Error('the write was given up'));
      all.commit?.();
    });
  }
}
