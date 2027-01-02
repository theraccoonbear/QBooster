// Keeps the text of the editor that is not saved to a file, and gives it back to the IDE at the next visit
// (docs/adr/1762-*.md). shell.mjs calls it for the commands that insert.bas adds to the IDE. FS is the IDE's
// file system. scripts/web-ide-unsaved-test.mjs tests it without a browser.
//
//   const unsaved = new Unsaved(panel);
//   await unsaved.start();                    // before the IDE looks for its own backup
//   unsaved.keep(position, folder, name);     // a change that is not saved
//   unsaved.written(file);                    // the IDE has written the text to this file
//   unsaved.none(file);                       // nothing is unsaved; the file of the program, '' without one
//   unsaved.none();                           // the text is empty: the one before it stays
//   unsaved.moved(file, other);               // the page itself has given this file another name
//   unsaved.placed(file);                     // and has written this one
//   unsaved.name                              // of the program on the screen, '' when there is nothing to download
//   unsaved.download();                       // that program, saved or not, as a file of the person's own
//   await unsaved.recover(file);              // the answer to the IDE's question was Yes
//   unsaved.idle                              // for the tests: nothing waits to be stored
//
// The IDE has the whole text in settings/undo.bin after each change, one entry for each. The page keeps the
// entry that is on the screen, and puts it back as the only one, with the empty file settings/autosave.bin by
// which the IDE knows that there is a backup. The records are in a database of this page's address in the
// browser, and leave it only by the person's own Download.
const FORMAT = 'QB64-PE 4.5.0, an entry of undo.bin';
const EVERY = 1000;        // ms between two writes while the text changes
const LIVED = 10000;       // ms after a recovery until it counts as one that worked
const PATIENCE = 10000;    // ms that the IDE waits for the database, before it shows or gets a text
const TRIES = 2;           // recoveries in a row that did not, after which the IDE does not get the text again
const WIDE = 100000;       // no column is beyond this one

// of the database, of the locks and in sessionStorage; beside the saved files' database (docs/adr/1067-*.md)
const place = 'qbooster:' + new URL('.', location.href).pathname + ':unsaved';

const equal = (a, b) => a.length === b.length && a.every((byte, i) => byte === b[i]);
const usable = (r) => typeof r?.id === 'string' && r.text instanceof Uint8Array;
const called = (name) => (typeof name === 'string' && name ? ', ' + name + ',' : '');
const whole = ({ path, name }) => (path + '/' + name).replace(/\/+/g, '/');
// not crypto.randomUUID, which a page without HTTPS does not have
const fresh = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, '0')).join('');
const reason = (e) => e?.message || String(e);
// The bytes as they are, in a file that the browser puts where it puts downloads. It may ask where, for as long as the
// person likes: the address is good until the next one
let given = '';
function give(name, data) {
  URL.revokeObjectURL(given);
  given = URL.createObjectURL(new Blob([data], { type: 'application/octet-stream' }));
  Object.assign(document.createElement('a'), { href: given, download: name || 'untitled.bas' }).click();
}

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

// Whether a text has nothing but spaces, tabs and empty lines, and whether that of an entry has
const empty = (text) => text.every((byte) => [9, 10, 13, 32].includes(byte));
const blank = (entry) => {
  const text = plain(entry);
  return !!text && empty(text);
};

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

// What a page keeps of a text is { id, data, over, dirty, sent }: the record's id; its path, name, entry, text and
// time; the ids of the records that it takes the place of; whether the record does not have the data yet; and
// whether there may be a record. The rules for all of them are in docs/adr/1762-*.md: only the page that made a
// record writes its text, and a page has the lock of what it deletes of others.
export class Unsaved {
  #panel;
  #root = '';               // the IDE's folder
  #db = null;
  #opening = null;
  #locks = new Map();       // of the records that are this page's: what gives each lock back
  #offered = null;          // the record that the IDE asks about: { id, r, held }
  #own = null;              // the text that is not saved
  #before = null;           // the last one, once the editor is empty: until there is another
  #file = '';               // of the program on the screen, when all of it is saved
  #saves = [];              // saved versions of which the browser may not have the file
  #declined = new Set();    // the records for which the answer was No: { id, r, held, closed }
  #boxes = new Map();       // what closes the box of a record
  #gone = new Set();        // ids of records to be deleted
  #timer = 0;
  #writes = 0;
  #waits = false;           // whether there is a newer text to store when the writes under way have ended
  #time = 0;                // of the last text
  #settling = false;
  #last = '';               // the file of the last save
  #tries = 0;
  #from = null;             // the record that was recovered, when it is not known whether another page has it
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
    // The browser may keep the page, to go back to it: until then the records are for any page
    window.addEventListener('pagehide', () => {
      leaving();
      [...this.#locks.keys()].forEach((id) => this.#release(id));
    });
    window.addEventListener('pageshow', (e) => e.persisted && this.#back());
  }

  get idle() {
    return !this.#timer && !this.#writes && !this.#settling;
  }

  async start() {
    if (this.#root)
      return;
    this.#root = FS.cwd();
    let mine = null, lost = null;
    try {
      mine = sessionStorage.getItem(place);
    } catch {
      // then the newest text comes first
    }
    try {
      await this.#timely(async (late) => {
        const records = (await this.#ask('readonly', (store) => store.getAll())).filter(usable)
          .sort((a, b) => (b.id === mine) - (a.id === mine) || b.time - a.time);
        for (const { id } of records) {
          const found = late() ? null : await this.#take(id);
          if (!found)
            continue;
          if (late()) {
            this.#release(id);
            continue;
          }
          const { r, held } = found;
          if (this.#inFile(r)) {
            if (held)
              this.#remove(id);
            else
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
            this.#offered = found;
            this.#remember(id);
            break;
          }
          if (lost)
            this.#release(id);
          else
            lost = found;
        }
      });
    } catch (e) {
      console.error('unsaved text is not read: ' + reason(e));
      this.#panel.tell('The page could not read the text that earlier visits may have left unsaved. It stays in this browser as it is, and the IDE asks about it at the next visit that can read it. Until then save your program to a file: this browser may not keep new text either.\n' + reason(e));
    }
    if (lost)
      this.#offer(lost, `The unsaved program${called(lost.r.name)} of an earlier visit could not be recovered. Its text stays in this browser until you press Delete.`);
    const probe = fresh();
    if (await this.#hold(probe) === null)
      this.#panel.tell('This browser does not let the page tell its tabs apart. Use the IDE in one tab only: a second one can offer the unsaved text of the first.');
    this.#release(probe);
  }

  // The answer is Yes. The IDE gets the folder and the name in this file; without a name it asks for one before
  // it saves. The try is counted before the IDE has the text, in case that is what ends the page
  async recover(file) {
    const found = this.#offered;
    this.#offered = null;
    const { path, name } = this.#place(found?.r);
    if (found) {
      const { id, r, held } = found;
      this.#own = this.#make({ path, name, entry: r.entry, text: r.text, time: r.time }, held ? [id] : []);
      this.#own.dirty = false;
      this.#from = held ? null : id;
      this.#tries = (Number(r.tries) || 0) + 1;
      try {
        const saved = await this.#timely(async (late) => {
          await this.#count(id, this.#tries);
          const after = held && !late() && typeof r.after === 'string' && await this.#take(r.after);
          return after && late() ? this.#release(after.id) : after;
        });
        if (saved?.held && this.#place(saved.r).name) {
          const { path, name, entry, text, time } = saved.r;
          this.#saves.push({ id: saved.id, data: { path, name, entry, text, time }, over: [], dirty: false, sent: true });
        } else if (saved)
          this.#release(saved.id);
      } catch (e) {
        this.#failed(e);
      }
    }
    FS.writeFile(file, path + '\n' + name + '\n');
    if (found)
      setTimeout(() => this.#lived(), LIVED);
  }

  // The result of work, for which the IDE waits: an error when it takes too long. Work goes on, and late() then says
  // that nobody waits for it any more
  #timely(work) {
    return new Promise((done, failed) => {
      let late = false;
      const timer = setTimeout(() => {
        late = true;
        failed(new Error(`The browser's database did not answer in ${PATIENCE / 1000} seconds.`));
      }, PATIENCE);
      work(() => late).then(done, failed).finally(() => clearTimeout(timer));
    });
  }

  // Texts of one millisecond, or of a clock that was put back, keep their order
  #now() {
    return this.#time = Math.max(Date.now(), this.#time + 1);
  }

  // position is where undo.bin has the text of the screen, counted from 1. It is copied here, as the IDE can
  // write over it later
  keep(position, path, name) {
    const entry = this.#entry(position);
    if (blank(entry))
      return this.none();
    this.#no();
    this.#own ??= this.#before ?? this.#make();
    this.#before = null;
    this.#own.data = { path, name, entry, time: this.#now() };
    this.#own.dirty = true;
    this.#soon();
  }

  // The text now belongs to a saved version, which takes the place of the ones before. Its record has the text of
  // the file, by which the next visit knows that the two are the same: the IDE lays out a line without a new entry
  written(path) {
    this.#no();
    this.#file = path;
    const own = this.#own, at = path.lastIndexOf('/');
    if (own) {
      const before = [path, whole(own.data)];
      this.#own = null;
      own.data = { ...own.data, path: path.slice(0, at) || '/', name: path.slice(at + 1), text: FS.readFile(path), time: this.#now() };
      own.dirty = true;
      for (const old of this.#saves.filter((s) => before.includes(whole(s.data)))) {
        this.#drop(old);
        own.over.push(...(old.sent ? [old.id] : []), ...old.over);
      }
      this.#saves.push(own);
      this.#write();
    } else if (!empty(FS.readFile(path)))
      this.#taken(path);
    this.#settle(path);
  }

  // The program is saved, or it is closed and its changes are not wanted. Without a path the editor is empty: all of
  // the text was cut, and only the IDE's Undo has it, or a clipboard, as long as the page lives. So its record stays
  // until the next text takes its place, whatever is opened or saved until then
  none(path) {
    this.#no();
    this.#file = path ?? '';
    if (this.#own && path === undefined) {
      this.#lived();
      this.#before = this.#own;
      this.#own = null;
      this.#write();
    } else if (this.#own) {
      this.#end(this.#own);
      this.#own = null;
      this.#tries = 0;
      this.#write();
    }
  }

  // A saved version that the browser may not have yet is now looked for, and offered, under the other name
  moved(from, to) {
    const at = to.lastIndexOf('/');
    if (this.#file === from)
      this.#file = to;
    // in a new record, as the old one may be of another page
    for (const saved of this.#saves.filter((s) => whole(s.data) === from)) {
      this.#drop(saved);
      this.#saves.push(this.#make({ ...saved.data, path: to.slice(0, at) || '/', name: to.slice(at + 1) }, [...(saved.sent ? [saved.id] : []), ...saved.over]));
    }
    this.#renamed(from, to);
  }

  placed(path) {
    this.#taken(path);
    this.#settle(path);
  }

  // The text before an empty editor belongs to this file, which has another name now
  #renamed(from, to) {
    const at = to.lastIndexOf('/'), before = this.#before;
    if (!before || whole(before.data) !== from)
      return;
    before.data = { ...before.data, path: to.slice(0, at) || '/', name: to.slice(at + 1) };
    before.dirty = true;
    this.#write();
  }

  // or the file is another program's now. Then the text has no name, so that a save of it after its recovery asks for
  // one and does not replace that program
  #taken(path) {
    this.#renamed(path, path.slice(0, path.lastIndexOf('/') + 1));
  }

  get name() {
    return this.#own ? this.#own.data.name || 'untitled.bas' : this.#file.replace(/.*\//, '');
  }

  // A saved program is given as its file is, whose line ends the IDE changes only with a save
  download() {
    const own = this.#own?.data, { name } = this;
    const data = own ? own.text ?? plain(own.entry) : FS.analyzePath(this.#file).exists && FS.readFile(this.#file);
    if (data)
      give(name, data);
    else
      this.#panel.tell(`The page does not have the text of ${name} any more.`);
  }

  // What the IDE says first after its question, when the answer was not Yes
  #no() {
    const found = this.#offered;
    if (!found)
      return;
    this.#offered = null;
    this.#declined.add(found);
    this.#offer(found, `You chose not to recover the unsaved program${called(found.r.name)} of an earlier visit. Its text is still in this browser. After Close it goes when the page next keeps a text.`);
  }

  #make(data = null, over = []) {
    const id = fresh();
    this.#hold(id);
    return { id, data, over, dirty: true, sent: false };
  }

  #drop(saved) {
    this.#saves = this.#saves.filter((s) => s !== saved);
  }

  // The text needs no record any more, nor do those that this one took the place of
  #end({ id, over, sent }) {
    for (const old of sent ? [id, ...over] : over)
      this.#gone.add(old);
  }

  // Whether the browser has the files of the saved versions, once it has stored what it had to
  async #settle(path) {
    this.#last = path;
    if (this.#settling)
      return;
    this.#settling = true;
    const storage = () => Module.qbrtState().storage;
    while (this.#writes || storage()?.busy)
      await new Promise((next) => setTimeout(next, 50));
    this.#settling = false;
    const last = this.#last, { state, dirs, error } = storage() ?? {};
    const why = state !== 'persistent' ? 'This browser does not store files' + (error ? ': ' + error : '')
      : error || (!dirs.some((dir) => last.startsWith(dir + '/')) ? `This browser keeps only files in ${dirs[0]}` : '');
    for (const saved of [...this.#saves])
      if (!error && [whole(saved.data), last].some((file) => this.#kept(file, saved.data.text))) {
        this.#drop(saved);
        this.#end(saved);
      }
    if (why && !this.#warned.has(last)) {
      this.#warned.add(last);
      const promised = this.#saves.some((s) => whole(s.data) === last && !s.dirty);
      this.#panel.tell(`The file ${last} is lost when this page goes.${promised ? ' The page keeps its text apart, and the IDE offers it at the next visit.' : ''}\n${why}`);
    }
    this.#write();
  }

  // The page has lived with the recovered text
  #lived() {
    if (!this.#tries || !this.#own)
      return;
    this.#tries = 0;
    this.#own.dirty = true;
    this.#soon();
    if (this.#from)
      this.#count(this.#from, 0).catch((e) => this.#failed(e));
    this.#from = null;
  }

  // While the text changes, a database that is slow has one write to do, and the next one has the newest text
  #soon() {
    this.#timer ||= setTimeout(() => {
      this.#timer = 0;
      if (this.#writes)
        this.#waits = true;
      else
        this.#write();
    }, EVERY);
  }

  #wrote() {
    this.#writes--;
    if (!this.#writes && this.#waits)
      this.#write();
  }

  // Stores what has changed and deletes what is to go, all or nothing. It waits for no write before it, as the
  // page may be about to go: the database does them in their order
  async #write() {
    clearTimeout(this.#timer);
    this.#timer = 0;
    this.#waits = false;
    const puts = [], gone = new Set(this.#gone);
    for (const kept of [this.#own, this.#before, ...this.#saves].filter((k) => k?.dirty)) {
      const { data, over } = kept, text = data.text ?? plain(data.entry);
      kept.dirty = false;
      if (!text) {
        this.#failed(new Error('the backup of the IDE is not as expected'));
        continue;
      }
      const after = !this.#saves.includes(kept) && this.#saves.find((s) => whole(s.data) === whole(data))?.id;
      puts.push({ kept, data, over: [...over], record: { id: kept.id, format: FORMAT, tries: this.#tries, after: after || null, ...data, text } });
      kept.sent = true;
      over.forEach((id) => gone.add(id));
    }
    if (puts.length)
      for (const { id, held, closed } of this.#declined)
        if (held && closed)
          gone.add(id);
    if (!puts.length && !gone.size)
      return;
    this.#remember((this.#own ?? this.#before ?? this.#saves.at(-1))?.id ?? '');
    this.#writes++;
    try {
      await this.#ask('readwrite', (store) => {
        puts.forEach(({ record }) => store.put(record));
        gone.forEach((id) => store.delete(id));
      });
      for (const { kept, over } of puts)
        kept.over = kept.over.filter((id) => !over.includes(id));
      if (puts.length)
        this.#told = false;
      this.#toldGone = false;
      for (const id of gone) {
        this.#gone.delete(id);
        this.#forget(id);
        this.#release(id);
      }
    } catch (e) {
      // tried again with the next change, and when the page is left
      for (const { kept, data } of puts)
        kept.dirty ||= kept.data === data;
      if (puts.length)
        this.#failed(e);
      else
        this.#stays(e);
    } finally {
      this.#wrote();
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

  #stays(e) {
    console.error('unsaved text is not deleted: ' + reason(e));
    if (!this.#toldGone)
      this.#panel.tell('The page could not delete an unsaved text that is no longer needed, and may offer it at the next visit.\n' + reason(e));
    this.#toldGone = true;
  }

  // The page is shown again after it was left. Other pages may have recovered or deleted its records since, or
  // have them now: so its texts get new ones at once. What the person declined is this page's again only if it is
  // there and no other page has it
  async #back() {
    const anew = (kept) => this.#make(kept.data, kept.sent ? [kept.id, ...kept.over] : kept.over);
    const others = [this.#offered, ...this.#declined].filter((found) => found);
    others.forEach((found) => { found.held = false; });
    this.#own &&= anew(this.#own);
    this.#before &&= anew(this.#before);
    this.#saves = this.#saves.map(anew);
    this.#write();
    try {
      for (const found of others) {
        const again = await this.#take(found.id);
        found.held = again?.held === true;
        if (!again) {
          this.#forget(found.id);
          if (this.#offered === found)
            this.#offered = null;
        }
      }
    } catch (e) {
      this.#failed(e);
    }
  }

  // The record is no longer there for this page
  #forget(id) {
    for (const found of this.#declined)
      if (found.id === id)
        this.#declined.delete(found);
    this.#boxes.get(id)?.();
  }

  // The box of a text that the IDE does not get
  #offer(found, words) {
    const { id, r } = found;
    const close = this.#panel.offer(words, {
      Download: () => give(typeof r.name === 'string' && r.name, r.text),
      // only the text of this box: without locks, the page that made the record can have written another since
      Delete: async () => {
        this.#toldGone = false;
        this.#writes++;
        try {
          await this.#ask('readwrite', (store) => {
            const get = store.get(id);
            get.onsuccess = () => usable(get.result) && equal(get.result.text, r.text) && store.delete(id);
          }, false);
          this.#forget(id);
          this.#release(id);
        } catch (e) {
          this.#stays(e);
        } finally {
          this.#wrote();
        }
      },
    }, () => {
      this.#boxes.delete(id);
      found.closed = true;
    });
    this.#boxes.set(id, close);
  }

  // A record as it is once no other page can change it, or null: { id, r, held }, held true when that is sure
  async #take(id) {
    const held = await this.#hold(id);
    if (held === false)
      return null;
    const lock = this.#locks.get(id);
    let r = null;
    try {
      r = await this.#ask('readonly', (store) => store.get(id));
      return usable(r) ? { id, r, held: held === true } : null;
    } finally {
      // not one that the page has got since, after it was left and shown again
      if (!usable(r) && this.#locks.get(id) === lock)
        this.#release(id);
    }
  }

  // The tries of a record, which are all that a page writes in one of another. Its text can have changed since
  #count(id, tries) {
    return this.#ask('readwrite', (store) => {
      const get = store.get(id);
      get.onsuccess = () => get.result && store.put({ ...get.result, tries });
    }, false);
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
    const { path, name } = this.#place(r);
    return !!name && this.#kept(path + '/' + name, r.text);
  }

  // Whether a file has this text, in a folder that the browser keeps
  #kept(file, text) {
    const { state, dirs } = Module.qbrtState().storage ?? {};
    return state === 'persistent' && dirs.some((dir) => file.startsWith(dir + '/')) && FS.analyzePath(file).exists &&
      FS.isFile(FS.stat(file).mode) && equal(FS.readFile(file), text);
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

  // At once when the database is open, as the page may be about to go. once: request makes all its requests at once
  #ask(mode, request, once = true) {
    return this.#db ? this.#transaction(mode, request, once) : this.#open().then(() => this.#transaction(mode, request, once));
  }

  #transaction(mode, request, once) {
    return new Promise((done, failed) => {
      const all = this.#db.transaction('texts', mode), asked = request(all.objectStore('texts'));
      all.oncomplete = () => {
        // Chrome says so before it gives a large result, when commit() has ended the transaction
        if (asked?.readyState === 'pending') {
          asked.onsuccess = () => done(asked.result);
          asked.onerror = () => failed(asked.error);
        } else
          done(asked?.result);
      };
      all.onabort = () => failed(all.error ?? new Error('the write was given up'));
      if (once)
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
