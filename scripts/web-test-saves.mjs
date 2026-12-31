// The saves of an earlier published Super Spaceguy Shooter are there and are read after the page has moved to
// this one (docs/adr/1067-*.md): what a player finds after an update of the game or of the page.
//
// usage: node scripts/web-test-saves.mjs --chrome BIN|--firefox BIN --url URL [--wasm jspi|asyncify] SET...
//        node scripts/web-test-saves.mjs --chrome BIN --url URL --make story|flight --from TEXT SET
//   URL   SSS's page, made by scripts/web-build.sh
//   SET   a file of runtime/tests/browser/sss-saves: all that an earlier published page had in the browser's
//         database after it was played. Its "from" names that page's commit on the branch gh-pages and SSS's
//   --make  writes SET: plays the page at URL, an earlier one, with one of the scripts MAKE below. SSS and the page
//         make the file and the database, nothing here does. The earlier page has the credentials of the
//         telemetry, so this runs only where there is no network (scripts/dev.sh). The page's files are apps/sss and
//         runtime of the commit on gh-pages, served in the same places
//
// For each SET, in a browser of its own, the database is filled as the earlier page left it, under this page's
// names. Then
//   - the game starts: the file of its settings is the same, byte for byte, and the game has made no other;
//   - the game is loaded again and plays STORY (a new story, or CONTINUE when the save has one), and saves:
//     every line is still in the file, but for the number of attempts, which is one more. SSS writes that file from
//     what it has read, so of a value that it did not read its own default would be there. That says nothing of a line
//     that has the default: in c61dd41 only "narration", "cam_r", "keys" and "tutorial_done". A story is read too, or it would not go on.
// What is in the browser's database in the end is that file.
// Prints one line per SET; exits 0 when all pass.
import { readFileSync, writeFileSync } from 'node:fs';
import { Browser as Firefox } from './web-bidi.mjs';
import { Browser, until } from './web-cdp.mjs';

const DIR = '/home/web_user/.config/sss', FILE = DIR + '/sss_settings.ini', SCRIPT = '/tmp/saves.txt';

// SSS's own scripts of input (its docs/cli.md); after tests/story and tests/playthrough there
const FLY = `@GS_CRAWL +60 FIRE ENTER
@GS_PLAYING +0 * FIRE
@GS_PLAYING +0 60 every 240 LEFT
@GS_PLAYING +60 60 every 240 UP
@GS_PLAYING +120 60 every 240 RIGHT
@GS_PLAYING +180 60 every 240 DOWN
`;
// the title's launch dialog on STORY; the dock is left by LAUNCH, which saves it
const NEW = `@GS_TITLE#1 +0 P
@GS_TITLE#1 +5 DOWN
@GS_TITLE#1 +10 P
@GS_DOCK +2 L
` + FLY;
const CONTINUE = `@GS_TITLE#1 +0 P
@GS_TITLE#1 +5 P
@GS_TITLE#1 +10 P
@GS_DOCK +2 L
` + FLY;
// the data notice with DON'T ASK AGAIN, the callsign ace7, the cards up to the title
const FIRST = `@GS_CONSENT +0 S
@GS_USERNAME +0 A
@GS_USERNAME +1 C
@GS_USERNAME +2 E
@GS_USERNAME +3 1 7
@GS_USERNAME +4 ENTER
@GS_USERNAME +6 ENTER
@GS_LEADIN +0 SPACE
@GS_LEADIN +1 SPACE
@GS_LEADIN +2 SPACE
@GS_INTRO +1 ESC
`;
const MAKE = {
  story: '#! seed 1\n#! args --god --nerf\n#! frames 2400\n' + FIRST + NEW,
  // the first six rows of the settings changed, then one flight, until the only ship is lost: a camera of the
  // player's own, a high score
  flight: `#! seed 1
#! args --nerf --ships 1 --shields 1
#! frames 5000
${FIRST}@GS_TITLE#1 +5 ESC
@GS_TITLE#1 +10 S
@GS_OPTIONS +5 LEFT
@GS_OPTIONS +10 DOWN
@GS_OPTIONS +15 LEFT
@GS_OPTIONS +20 DOWN
@GS_OPTIONS +25 LEFT
@GS_OPTIONS +30 DOWN
@GS_OPTIONS +35 LEFT
@GS_OPTIONS +40 DOWN
@GS_OPTIONS +45 LEFT
@GS_OPTIONS +50 DOWN
@GS_OPTIONS +55 RIGHT
@GS_OPTIONS +60 ESC
@GS_TITLE#2 +5 P
@GS_TITLE#2 +10 P
@GS_CRAWL +60 FIRE ENTER
@GS_PLAYING#1 +30 TAB
@GS_PLAYING#1 +35 10 UP
@GS_PLAYING#1 +50 TAB
@GS_PLAYING#1 +60 * FIRE
@GS_DOCK +2 L
`,
};

const opt = {}, sets = [];
for (let i = 2; i < process.argv.length; i++) {
  if (process.argv[i].startsWith('--'))
    opt[process.argv[i].slice(2)] = process.argv[++i];
  else
    sets.push(process.argv[i]);
}
if (!opt.chrome === !opt.firefox || !opt.url || !sets.length || opt.make && (!MAKE[opt.make] || !opt.from || sets.length > 1)) {
  console.error('usage: web-test-saves.mjs --chrome BIN|--firefox BIN --url URL [--wasm jspi|asyncify] SET...\n       web-test-saves.mjs --chrome BIN --url URL --make story|flight --from TEXT SET');
  process.exit(2);
}

// In the page: the databases of its folder, under the name of the folder each is for, as JSON and back. An entry is
// a Date, a Map, bytes, which are text in all that SSS keeps, or plain
const STORE = `(() => {
  const up = +qbrtConfig.storageUp || 0, dir = new URL('.', location.href).pathname.split('/');
  const prefix = 'qbooster:' + dir.slice(0, dir.length - 1 - up).join('/') + '/:';
  const wait = (r) => new Promise((res, rej) => { r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
  const pack = (v) => v instanceof Date ? { date: v.toISOString() } : v instanceof Map ? { map: [...v].map(([k, x]) => [k, pack(x)]) } :
    ArrayBuffer.isView(v) ? { text: new TextDecoder('utf-8', { fatal: true }).decode(v) } :
    v && typeof v === 'object' ? { object: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, pack(x)])) } : v;
  const unpack = (v) => !v || typeof v !== 'object' ? v : v.date ? new Date(v.date) : v.map ? new Map(v.map.map(([k, x]) => [k, unpack(x)])) :
    'text' in v ? new TextEncoder().encode(v.text) : Object.fromEntries(Object.entries(v.object).map(([k, x]) => [k, unpack(x)]));
  const open = (name, version) => {
    const r = indexedDB.open(prefix + name, version);
    r.onupgradeneeded = () => r.result.createObjectStore('FILE_DATA').createIndex('timestamp', 'timestamp', { unique: false });
    return wait(r);
  };
  return {
    async read() {
      const all = {};
      for (const { name, version } of await indexedDB.databases())
        if (name.startsWith(prefix)) {
          const db = await open(name.slice(prefix.length)), store = db.transaction('FILE_DATA').objectStore('FILE_DATA');
          const [keys, values] = await Promise.all([wait(store.getAllKeys()), wait(store.getAll())]);
          all[name.slice(prefix.length)] = { version, entries: Object.fromEntries(keys.map((k, i) => [k, pack(values[i])])) };
          db.close();
        }
      return JSON.stringify(all);
    },
    async fill(all) {
      const there = (await indexedDB.databases()).filter((d) => d.name.startsWith(prefix));
      if (there.length)
        throw new Error('the browser has files of this page before the test: ' + JSON.stringify(there));
      for (const name in all) {
        const db = await open(name, all[name].version), t = db.transaction('FILE_DATA', 'readwrite');
        for (const k in all[name].entries)
          t.objectStore('FILE_DATA').put(unpack(all[name].entries[k]), k);
        await new Promise((res, rej) => { t.oncomplete = res; t.onabort = () => rej(t.error); });
        db.close();
      }
      return 1;
    },
    // the files of settings that there are, wherever the game may look for them
    files() {
      const all = [], walk = (path) => {
        const { mode, contents } = Module.qbrtFS.analyzePath(path || '/').object;
        if ((mode & 0o170000) !== 0o040000)
          return path.endsWith('/sss_settings.ini') && all.push(path);
        for (const name in contents)
          if (!['/dev', '/proc'].includes(path + '/' + name))
            walk(path + '/' + name);
      };
      walk('');
      return all.join(' ');
    },
    // the file as the game has it
    file() {
      const found = Module.qbrtFS.analyzePath('${FILE}');
      return found.exists ? new TextDecoder().decode(Uint8Array.from(found.object.contents).subarray(0, found.object.usedBytes)) : null;
    },
  };
})()`;
const stored = async (page) => JSON.parse(await page.eval(STORE + '.read()'));
const textIn = (all) => Object.values(all).map((d) => d.entries[FILE]?.object.contents.text).filter((t) => t !== undefined);

// loads the page with these arguments in the tab and starts the game with a click; before(page) runs just before that
async function start(page, args, before) {
  const url = new URL(opt.url), load = String(Math.random());
  url.search = new URLSearchParams({ args, load, ...(opt.wasm ? { wasm: opt.wasm } : {}) });
  await page.eval('(location.href = ' + JSON.stringify(url.href) + ', 1)');
  const at = await until('the page to be ready', () => page.eval(
    `location.search.includes('${load}') && window.qbrtPage && ['ready', 'error'].includes(qbrtPage.phase) && [qbrtPage.phase, qbrtPage.mechanism, qbrtPage.errors]`).catch(() => false), 60000)
    .catch(async (e) => { throw new Error(e.message + ', the tab is at ' + await page.eval('location.href')); });
  if (at[0] === 'error')
    throw new Error('the page failed: ' + at[2]);
  if (opt.wasm && at[1] !== opt.wasm)
    throw new Error(`the page loaded ${at[1]}, not ${opt.wasm}`);
  await before?.();
  await page.mouse('mousePressed', 5, 5, 'left', { buttons: 1 });
  await page.mouse('mouseReleased', 5, 5, 'left');
  await until('the game to start', () => page.eval(`qbrtPage.phase !== 'ready' && (qbrtPage.phase !== 'running' || Module.qbrtState().storage?.state !== undefined && qbrtPage.frames() >= 60)`), 60000);
  const kept = await page.eval('[Module.qbrtState().storage.state, Module.qbrtState().storage.error].join(" ")');
  if (!kept.startsWith('persistent'))
    throw new Error('the page keeps no files: ' + kept);
  return at[1];
}
const idle = (page) => until('the files to be written back', () => page.eval('Module.qbrtStorageIdle()'), 30000);

// plays a script of input to its last frame; the game's file then
async function play(page, args, script) {
  await start(page, `${args} --input-script ${SCRIPT} --settings-dir ${DIR}`.trim(), () => page.eval(`(Module.qbrtFS.writeFile('${SCRIPT}', ${JSON.stringify(script)}), 1)`));
  await until('the game to end', () => page.eval("qbrtPage.phase !== 'running'"), 300000);
  const end = await page.eval('[qbrtPage.phase, qbrtPage.exitCode, qbrtPage.errors].join(" ")');
  if (end !== 'ended 0 ')
    throw new Error('the game ended with: ' + end.slice(0, 500));
  await idle(page);
  return page.eval(STORE + '.file()');
}

const values = (text) => new Map(text.split(/\r?\n/).filter(Boolean).map((l) => [l.slice(0, l.indexOf('=')), l.slice(l.indexOf('=') + 1)]));

async function check(page, set) {
  const { databases } = JSON.parse(readFileSync(set, 'utf8')), [old] = textIn(databases), was = values(old);
  const mechanism = await start(page, '--no-telem', () => page.eval(`${STORE}.fill(${JSON.stringify(databases)})`));
  const same = (what, want, got) => {
    if (got !== want)
      throw new Error(`${what}:\n${got}\nand not:\n${want}`);
  };
  same('the file after the start', old, await page.eval(STORE + '.file()'));
  same('the files of settings after the start', FILE, await page.eval(STORE + '.files()'));
  await idle(page);

  // a new story needs the frames of the first level
  const script = was.has('story_attempts') ? '#! frames 400\n' + CONTINUE : '#! frames 1000\n' + NEW;
  const text = await play(page, '--no-telem', '#! seed 1\n#! args --god --nerf --scene title\n' + script), now = values(text ?? '');
  const lost = [...was].filter(([k, v]) => k !== 'story_attempts' && now.get(k) !== v).map(([k, v]) => `${k} is '${now.get(k)}', not '${v}'`);
  if (+now.get('story_attempts') !== +(was.get('story_attempts') ?? 0) + 1)
    lost.push(`story_attempts is '${now.get('story_attempts')}' after '${was.get('story_attempts')}'`);
  if (!now.get('story_dock1'))
    lost.push('no dock is saved');
  if (lost.length)
    throw new Error('after a story: ' + lost.join('; '));
  same('the file that is stored', text, textIn({ files: (await stored(page)).files }).join('\n--- and\n'));
  return `${was.size} lines of an earlier version kept, ${was.has('story_attempts') ? 'its story goes on' : 'then a story'} (${mechanism})`;
}

async function make(page, set) {
  const text = await play(page, '', MAKE[opt.make]), databases = await stored(page);
  for (const t of textIn(databases))
    if (t !== text)
      throw new Error('the stored file is not the game\'s: ' + t);
  writeFileSync(set, JSON.stringify({ from: opt.from, databases }, null, 1) + '\n');
  return 'made of ' + opt.from + ':\n' + text;
}

let failed = 0;
for (const set of sets) {
  const begun = Date.now(), logs = [], log = (l) => logs.push(l);
  let browser, note;
  try {
    browser = await (opt.firefox ? Firefox.launch(opt.firefox, { log }) : Browser.launch(opt.chrome, { log }));
    const page = await browser.page(new URL('config.js', opt.url).href);
    // or that navigation may end after the next one has begun, and take its place
    await until('the tab', () => page.eval("location.pathname.endsWith('/config.js') && document.readyState === 'complete'").catch(() => false));
    note = 'ok: ' + await (opt.make ? make : check)(page, set);
  } catch (e) {
    failed++;
    note = 'FAIL ' + e.message + logs.slice(-10).map((l) => '\n  log: ' + l.slice(0, 300)).join('');
  } finally {
    await browser?.close();
  }
  console.log(`web-test-saves ${set.replace(/.*\/|\.json$/g, '')}: ${note} (${((Date.now() - begun) / 1000).toFixed(1)} s)`);
}
process.exit(failed ? 1 : 0);
