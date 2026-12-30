// Keeps the text of the editor that is not saved to a file, and gives it back to the IDE at the next visit
// (docs/adr/1762-*.md). shell.mjs calls it for the commands that insert.bas adds to the IDE. FS is the IDE's
// file system. scripts/web-ide-unsaved-test.mjs tests it without a browser.
//
//   const unsaved = new Unsaved(panel);
//   await unsaved.start();                    // before the IDE looks for its own backup
//   unsaved.keep(position, folder, name);     // a change that is not saved
//   unsaved.written(file);                    // the IDE has written the text to this file
//   unsaved.none(position);                   // nothing is unsaved
//   await unsaved.recover(file);              // the answer to the IDE's question was Yes
//   unsaved.idle                              // for the tests: nothing waits to be stored
//
// The IDE has the whole text in settings/undo.bin after each change, one entry for each. The page keeps the
// entry that is on the screen, and puts it back as the only one, with the empty file settings/autosave.bin by
// which the IDE knows that there is a backup. The records are in a database of this page's address in the
// browser, one for each tab, and leave it only by the person's own Download.
const FORMAT = 'QB64-PE 4.5.0, an entry of undo.bin';
const EVERY = 1000;        // ms between two writes while the text changes
const LIVED = 10000;       // ms after a recovery until it counts as one that worked
const TRIES = 2;           // recoveries in a row that did not, after which the IDE does not get the text again
const WIDE = 100000;       // no column is beyond this one

// of the database, of the locks and in sessionStorage; beside the saved files' database (docs/adr/1067-*.md)
const place = 'qbooster:' + new URL('.', location.href).pathname + ':unsaved';

const equal = (a, b) => a.length === b.length && a.every((byte, i) => byte === b[i]);
const usable = (r) => typeof r?.id === 'string' && r.text instanceof Uint8Array;
const called = (name) => (typeof name === 'string' && name ? ', ' + name + ',' : '');
const reason = (e) => e?.message || String(e);

// The text of an entry, its lines ended by line feeds, or null when it is not a whole entry. All numbers have
// 4 bytes: the length of what is between the first and the last, which has it too; column and line of the
// screen, and of the cursor; whether there is a selection, and its column and line; how many lines; the current
// line, and where it is in the text; how many bookmarks, and line and column of each; the length of the text;
// and each line between its length and its length.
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

// An entry for the IDE, or null. What says where something is in the text is put right: the IDE does not check it
function checked(entry) {
  if (!(entry instanceof Uint8Array) || !plain(entry))
    return null;
  const good = entry.slice(), view = new DataView(good.buffer), lines = view.getInt32(32, true);
  const set = (at, n) => view.setInt32(at, n, true);
  const within = (at, most) => {
    const n = view.getInt32(at, true), is = n >= 1 && n <= most;
    if (!is)
      set(at, 1);
    return is;
  };
  for (let at = 4; at < 20; at += 8) {
    within(at, WIDE);
    within(at + 4, lines);
  }
  const selected = view.getInt32(20, true) === 1 && within(24, WIDE) && within(28, lines);
  if (!selected)
    [20, 24, 28].forEach((at) => set(at, 0));
  // the current line is the first, which is at the start of the text
  set(36, 1);
  set(40, 1);
  for (let i = 0; i < view.getInt32(44, true); i++) {
    within(48 + 8 * i, lines);
    within(52 + 8 * i, WIDE);
  }
  return good;
}

export class Unsaved {
  #panel;
  #root = '';               // the IDE's folder
  #db = null;
  #opening = null;
  #locks = new Map();       // of the records that are this tab's: what gives each lock back
  #id = crypto.randomUUID();
  #stored = false;          // there may be a record with this id, and it is this tab's
  #offered = null;          // the record that the IDE asks about
  #recovered = false;       // the IDE has it, and has not said so yet
  #now = null;              // what is to be kept: { path, name, entry, text }
  #changed = false;         // the record does not have it yet
  #timer = 0;
  #saved = null;            // #now is in a file, of which the browser may not have a copy: { id, path, on }
  #left = [];               // the same of programs that are closed
  #declined = new Map();    // the records for which the answer was No, and whether their box was closed
  #boxes = new Map();       // what closes the box of a record
  #gone = new Set();        // records to be deleted
  #writes = 0;
  #saves = 0;
  #tries = 0;
  #told = false;            // that text is not kept, since text was last kept
  #toldGone = false;
  #warned = new Set();      // the files of which the page has said that they are not kept

  constructor(panel) {
    this.#panel = panel;
    const leaving = () => {
      this.#lived();
      this.#write();
    };
    document.addEventListener('visibilitychange', () => document.visibilityState === 'hidden' && leaving());
    // The browser may keep the page, to go back to it: until then the records are for any tab
    let mine = [];
    window.addEventListener('pagehide', () => {
      leaving();
      mine = [...this.#locks.keys()];
      mine.forEach((id) => this.#release(id));
    });
    window.addEventListener('pageshow', (e) => e.persisted && this.#back(mine));
  }

  get idle() {
    return !this.#timer && !this.#writes && !this.#saves;
  }

  async start() {
    if (this.#root)
      return;
    this.#root = FS.cwd();
    let mine = null, records = [], lost = null, apart = true;
    try {
      mine = sessionStorage.getItem(place);
    } catch {
      // then the newest text comes first
    }
    try {
      records = (await this.#ask('readonly', (store) => store.getAll())).filter(usable)
        .sort((a, b) => (b.id === mine) - (a.id === mine) || b.time - a.time);
    } catch (e) {
      this.#failed(e);
    }
    for (const { id } of records) {
      const held = await this.#hold(id);
      if (held === false)
        continue;
      apart &&= held;
      // only now does no other tab change it
      let r;
      try {
        r = await this.#ask('readonly', (store) => store.get(id));
      } catch (e) {
        this.#failed(e);
        break;
      }
      if (!usable(r) || this.#inFile(r)) {
        if (usable(r) && held)
          this.#remove(id);
        this.#release(id);
        continue;
      }
      const entry = r.format === FORMAT && !(r.tries >= TRIES) && checked(r.entry);
      if (entry) {
        const file = new Uint8Array(12 + entry.length);
        // the oldest and the newest entry are at 13, counted from 1
        file.set([13, 0, 0, 0, 13]);
        file.set(entry, 12);
        FS.writeFile(this.#root + '/settings/undo.bin', file);
        FS.writeFile(this.#root + '/settings/autosave.bin', '');
        this.#offered = r;
        break;
      }
      if (lost)
        this.#release(id);
      else
        lost = r;
    }
    apart &&= await this.#hold(this.#id);
    this.#remember(this.#offered?.id ?? this.#id);
    if (lost)
      this.#offer(lost, `An unsaved program of an earlier visit${called(lost.name)} could not be recovered in the IDE, so the page started without it. It stays in this browser until you delete it.`);
    if (!apart)
      this.#panel.tell('This browser does not let the page tell its tabs apart. Use the IDE in one tab only: a second one can offer or replace the unsaved text of the first.');
  }

  // The answer is Yes. The IDE gets the folder and the name in this file; without a name it asks for one before
  // it saves. The try is counted before the IDE has the text, in case that is what ends the page
  async recover(file) {
    const r = this.#offered;
    this.#offered = null;
    const { path, name } = this.#place(r);
    if (r) {
      this.#release(this.#id);
      this.#id = r.id;
      this.#stored = this.#recovered = true;
      this.#tries = (Number(r.tries) || 0) + 1;
      try {
        await this.#ask('readwrite', (store) => store.put({ ...r, tries: this.#tries }));
      } catch (e) {
        this.#failed(e);
      }
    }
    FS.writeFile(file, path + '\n' + name + '\n');
  }

  // position is where undo.bin has the text of the screen, counted from 1. It is copied here, as the IDE can
  // write over it later
  keep(position, path, name) {
    this.#no();
    this.#now = { path, name, entry: this.#entry(position) };
    this.#changed = true;
    if (this.#saved)
      this.#saved.on = false;
    this.#saved = null;
    if (this.#recovered) {
      this.#recovered = false;
      setTimeout(() => this.#lived(), LIVED);
    }
    this.#timer ||= setTimeout(() => this.#write(), EVERY);
  }

  // The record stays until the browser has the file. It gets the text of the file, by which the next visit knows
  // that the two are the same: the IDE lays out a line without a new entry
  written(path) {
    if (!this.#now)
      return;
    const at = path.lastIndexOf('/');
    this.#now = { ...this.#now, path: path.slice(0, at) || '/', name: path.slice(at + 1), text: FS.readFile(path) };
    this.#changed = true;
    this.#write();
    if (this.#saved)
      this.#saved.on = false;
    this.#saved = { id: this.#id, path, on: true };
    this.#settle(this.#saved);
  }

  // The program is saved or closed
  none(position) {
    this.#no();
    if (this.#saved) {
      // the IDE also says this when it only checks the same text again
      const entry = position && this.#entry(position);
      if (entry && equal(plain(entry) ?? [], plain(this.#now.entry) ?? []))
        return;
      this.#left.push(this.#saved);
      this.#another();
    } else {
      if (this.#stored)
        this.#remove(this.#id);
      this.#forget();
    }
  }

  // What the IDE says first after its question, when the answer was not Yes
  #no() {
    const r = this.#offered;
    if (!r)
      return;
    this.#offered = null;
    this.#declined.set(r.id, false);
    this.#remember(this.#id);
    this.#offer(r, `You chose not to recover the unsaved program${called(r.name)} of an earlier visit. It is still in this browser: download it or delete it. If you close this, it is deleted when the page next keeps an unsaved text.`);
  }

  #forget() {
    clearTimeout(this.#timer);
    this.#timer = this.#tries = 0;
    this.#now = this.#saved = null;
    this.#stored = this.#changed = this.#recovered = false;
  }

  // The next text gets a record of its own
  #another() {
    this.#forget();
    this.#id = crypto.randomUUID();
    this.#hold(this.#id);
    this.#remember(this.#id);
  }

  async #settle(saved) {
    this.#saves++;
    try {
      const storage = () => Module.qbrtState().storage;
      while (saved.on && (this.#writes || storage()?.busy))
        await new Promise((next) => setTimeout(next, 50));
      if (!saved.on)
        return;
      const { state, dirs, error } = storage() ?? {};
      const why = state !== 'persistent' ? 'This browser does not store files' + (error ? ': ' + error : '')
        : !dirs.some((dir) => saved.path.startsWith(dir + '/')) ? `${saved.path} is not in a folder that this browser keeps. To keep the file, save it in ${dirs[0]}`
          : error;
      if (!why) {
        const written = this.#remove(saved.id);
        this.#left = this.#left.filter((other) => other !== saved);
        if (this.#saved === saved)
          this.#forget();
        await written;
      } else if (!this.#warned.has(saved.path)) {
        this.#warned.add(saved.path);
        this.#panel.tell(`The file ${saved.path} is lost when this page goes.${this.#told ? '' : ' The page keeps its text apart, and the IDE offers it at the next visit.'}\n${why}`);
      }
    } finally {
      this.#saves--;
    }
  }

  // The page has lived with the recovered text
  #lived() {
    if (this.#tries && this.#now) {
      this.#tries = 0;
      this.#changed = true;
      this.#timer ||= setTimeout(() => this.#write(), EVERY);
    }
  }

  // Stores what has changed and deletes what is to go, all or nothing; whether it did. It waits for no write
  // before it, as the page may be about to go: the database does them in their order
  async #write() {
    clearTimeout(this.#timer);
    this.#timer = 0;
    const now = this.#changed ? this.#now : null;
    let record = null;
    this.#changed = false;
    if (now) {
      const text = now.text ?? plain(now.entry);
      if (!text) {
        this.#failed(new Error('the backup of the IDE is not as expected'));
        return false;
      }
      record = { id: this.#id, format: FORMAT, time: Date.now(), tries: this.#tries, ...now, text };
      this.#stored = true;
      this.#gone.delete(record.id);
      for (const [id, closed] of this.#declined)
        if (closed)
          this.#gone.add(id);
      // an older text of the same file
      for (const old of this.#left)
        if (old.path === (now.path + '/' + now.name).replace(/\/+/g, '/')) {
          old.on = false;
          this.#gone.add(old.id);
        }
    }
    const gone = [...this.#gone];
    if (!record && !gone.length)
      return true;
    this.#writes++;
    try {
      await this.#ask('readwrite', (store) => {
        if (record)
          store.put(record);
        gone.forEach((id) => store.delete(id));
      });
      if (record)
        this.#told = false;
      this.#toldGone = false;
      for (const id of gone) {
        this.#gone.delete(id);
        this.#declined.delete(id);
        this.#left = this.#left.filter((old) => old.id !== id);
        this.#boxes.get(id)?.();
        // not of a record that this tab has stored since
        if (id !== this.#id)
          this.#release(id);
      }
      return true;
    } catch (e) {
      if (record) {
        // tried again with the next change, and when the page is left
        this.#changed ||= now === this.#now;
        this.#failed(e);
      } else {
        console.error('unsaved text is not deleted: ' + reason(e));
        if (!this.#toldGone)
          this.#panel.tell('The page could not delete an unsaved text that is no longer needed, and may offer it at the next visit.\n' + reason(e));
        this.#toldGone = true;
      }
      return false;
    } finally {
      this.#writes--;
    }
  }

  #remove(id) {
    this.#gone.add(id);
    return this.#write();
  }

  #failed(e) {
    console.error('unsaved text is not kept: ' + reason(e));
    if (!this.#told)
      this.#panel.tell('This browser does not let the page keep text that is not saved: a reload or a crash of the page loses it. Save your program to a file.\n' + reason(e));
    this.#told = true;
  }

  // The page is shown again after it was left. Another tab can have a record since
  async #back(mine) {
    for (const id of mine)
      if (await this.#hold(id) === false) {
        this.#declined.delete(id);
        this.#boxes.get(id)?.();
        this.#left = this.#left.filter((old) => old.id !== id);
        if (this.#offered?.id === id)
          this.#offered = null;
        if (id === this.#id) {
          if (this.#saved)
            this.#saved.on = false;
          this.#saved = null;
          this.#id = crypto.randomUUID();
          this.#hold(this.#id);
          this.#remember(this.#id);
        }
      }
    // or have deleted it
    this.#changed = !!this.#now;
    this.#write();
  }

  // The box of a text that the IDE does not get
  #offer({ id, name, text }, words) {
    const close = this.#panel.offer(words, {
      Download: () => {
        const url = URL.createObjectURL(new Blob([text], { type: 'application/octet-stream' }));
        Object.assign(document.createElement('a'), { href: url, download: typeof name === 'string' && name || 'untitled.bas' }).click();
        setTimeout(() => URL.revokeObjectURL(url), 60000);
      },
      Delete: () => {
        this.#toldGone = false;
        this.#remove(id);
      },
    }, () => {
      this.#boxes.delete(id);
      if (this.#declined.has(id))
        this.#declined.set(id, true);
    });
    this.#boxes.set(id, close);
  }

  // The entry at a place of undo.bin
  #entry(position) {
    const file = FS.open(this.#root + '/settings/undo.bin', 'r');
    try {
      const size = new Uint8Array(4);
      FS.read(file, size, 0, 4, position - 1);
      const entry = new Uint8Array(new DataView(size.buffer).getInt32(0, true) + 8);
      FS.read(file, entry, 0, entry.length, position - 1);
      return entry;
    } finally {
      FS.close(file);
    }
  }

  // The folder and the name of a record, which come from the browser's storage: only a folder that is there and is
  // not the IDE's own, and a name without a path. Without the folder there is no name either
  #place(r) {
    const path = typeof r?.path === 'string' ? r.path.replace(/\/+/g, '/') : '', name = typeof r?.name === 'string' ? r.name : '';
    const below = (dir) => (path + '/').startsWith(dir + '/');
    if (!path.startsWith('/') || /[\0-\x1f\u{fffd}]|\/\.\.?(\/|$)/u.test(path) || ['/dev', '/proc', this.#root + '/settings', this.#root + '/internal'].some(below) ||
      !FS.analyzePath(path).exists || !FS.isDir(FS.stat(path).mode))
      return { path: '', name: '' };
    return { path, name: /^[^\0-\x1f\/\\\u{fffd}]+$/u.test(name) && !/^\.\.?$/.test(name) ? name : '' };
  }

  // Whether the browser has the text of a record in its file: then only the record was not deleted
  #inFile(r) {
    const { path, name } = this.#place(r), { state, dirs } = Module.qbrtState().storage ?? {}, file = path + '/' + name;
    return !!name && state === 'persistent' && dirs.some((dir) => file.startsWith(dir + '/')) && FS.analyzePath(file).exists &&
      FS.isFile(FS.stat(file).mode) && equal(FS.readFile(file), r.text);
  }

  // Which record is the tab's own after a reload. Without it the newest comes first
  #remember(id) {
    try {
      sessionStorage.setItem(place, id);
    } catch {
      // the browser refuses it
    }
  }

  // Whether this tab has the record from now on: until it is gone, however that happens, or gives it back, no
  // other tab gets it. null when the browser does not say
  #hold(id) {
    return new Promise((done) => {
      const unknown = (e) => {
        console.error('no lock: ' + reason(e));
        done(null);
      };
      try {
        navigator.locks.request(place + ' ' + id, { ifAvailable: true }, (lock) => {
          done(lock !== null);
          return lock && new Promise((free) => this.#locks.set(id, free));
        }).catch(unknown);
      } catch (e) {
        unknown(e);
      }
    });
  }

  #release(id) {
    this.#locks.get(id)?.();
    this.#locks.delete(id);
  }

  // At once when the database is open, as the page may be about to go
  #ask(mode, request) {
    return this.#db ? this.#transaction(mode, request) : this.#open().then(() => this.#transaction(mode, request));
  }

  #transaction(mode, request) {
    return new Promise((done, failed) => {
      const all = this.#db.transaction('texts', mode), asked = request(all.objectStore('texts'));
      all.oncomplete = () => done(asked?.result);
      all.onabort = () => failed(all.error ?? new Error('the write was given up'));
      all.commit?.();
    });
  }

  #open() {
    this.#opening ??= new Promise((done, failed) => {
      const open = indexedDB.open(place);
      open.onupgradeneeded = () => open.result.createObjectStore('texts', { keyPath: 'id' });
      open.onsuccess = () => {
        this.#db = open.result;
        // the browser can take the connection away; the next request makes another
        this.#db.onclose = () => { this.#db = null; };
        done();
      };
      open.onerror = () => failed(open.error);
    }).finally(() => { this.#opening = null; });
    return this.#opening;
  }
}
