// Runs a page built by scripts/web-build.sh in headless Chrome and checks it
// (scripts/web-test.sh; docs/adr/1066-*.md).
//
// usage: node scripts/web-test.mjs --chrome BIN --url URL --wasm jspi|asyncify --check case|earlykeys|title|icon|clipboard|touch|pads|touchoff|keyboard|ask|line|text|box|field|keyswitch|resize|sss|deepcable|artillery|qtrek|mars-rescue|revolution|sssnet|persist|keep|ops|hidden|autoframes|run|sound|qbasicsound|nopromising|keepalive|gallery|redirect
//            [--case FILE.bas] [--expected FILE.txt] [--shot FILE] [--touch 1]
//            [--compare FILE [--ignore REGEX]] [--name NAME] [--other URL]
//            [--mutate 1 [--expect-fail 1]] [--report FILE]
//            [--kind KIND] [--seed N] [--batches N] [--seconds N]
//
//   case  a conformance input case built for the browser: its input script
//         (the "'> " lines, docs/adr/1055-*.md) is played into the page as a
//         person would, Chrome's own key and mouse events (DevTools
//         Input.dispatchKeyEvent and dispatchMouseEvent; the keys as the
//         KeyboardEvent.code of the physical key), and its console output
//         must equal the blessed output. Its lines of console input (the "'< " lines, docs/adr/1290-*.md) are
//         typed into the page's line, each when the program asks. A "wait FILE" waits for FILE in the
//         program's directory (/app) in its file system. With --touch 1 the
//         page is on a touch screen and is started with a tap, and the left
//         button is a finger (Input.dispatchTouchEvent): it goes down at the
//         pointer's position on "press 1", moves with "move" while down and
//         lifts on "release 1"; a script that moves the pointer with no
//         button held except right before a press, or uses another button,
//         cannot be played so.
//   earlykeys  runtime/tests/browser/early_keys.bas: 600 taps are sent while the program does not
//         read keys and all wait in the page's key queue (earlyKeys() below; docs/adr/1670-*.md).
//   title runtime/tests/browser/title.bas: each _TITLE is the page's title, and it was not before the
//         program ran (title() below; docs/adr/1337-*.md).
//   icon  runtime/tests/browser/icon.bas: the page has no favicon before the program runs, then each
//         image given to _ICON is its favicon, pixel for pixel (icon() below; docs/adr/1691-*.md).
//   clipboard  runtime/tests/browser/clipboard.bas: what the program sets is on the system clipboard,
//         a paste brings the system's text with its key, and the system clipboard is never read
//         otherwise (clipboard() below; docs/adr/1709-*.md).
//   touch runtime/tests/pads/touch.bas on a phone's screen (844 by 390, in
//         landscape): the touch controls come on by themselves, a sequence
//         of taps on them and drags of the stick is played as touches, and
//         the output must equal the expected file (runtime/tests/pads/
//         touch.txt, which scripts/pad-test.sh checks against the same
//         sequence as a QBRT_PADS script; docs/adr/1071-*.md).
//   pads  runtime/tests/browser/pads.bas, which prints what it sees of the
//         controllers (_DEVICES, _DEVICE$, _BUTTON, _AXIS), against synthetic
//         gamepads (navigator.getGamepads replaced): the standard mapping's
//         translation of every control, a pad that is held at first sight,
//         disconnect, reconnect and a new pad at the same index with input
//         held, blur and hiding, a pad with another mapping, and a standard
//         pad with fewer or more controls than the layout (pads()
//         below; docs/adr/1498-*.md). With --touch 1, on a phone's screen:
//         the touch controls' numbering equals a standard gamepad's.
//   sss   SSS's game: it starts, shows frames, takes keys, plays audio and
//         reports no error over 600 frames, and its settings directory is
//         in the page's kept files; the frame rate is printed. With
//         --touch 1, on a phone's screen in landscape and then in portrait:
//         the touch controls are on and cover neither the canvas nor each
//         other, lie inside the viewport, and taps on them are taken; the
//         screenshot (--shot) is taken in each orientation.
//   sssnet  SSS built with an unreachable telemetry server and started with
//         no arguments: it is answered through the data notice and callsign
//         prompt, its leaderboard request fails in the browser, and it keeps
//         running without a message on stderr (sssNet() below).
//   persist  files a program leaves are there after the page is reloaded
//         (persist() below; docs/adr/1067-*.md).
//   keep  the kept files with a fault put in (scripts/web-test-keep.mjs; --kind
//         same|idle|fill|refused|closed|import|tabs; docs/adr/1067-*.md).
//   ops   the kept files under any order of operations: no stored file is lost
//         (scripts/web-test-ops.mjs; --kind sequences|random, and for random --seed,
//         --batches and --seconds; docs/adr/1067-*.md).
//   hidden  the page-hidden file /tmp/qbrt_hidden (hidden() below; --kind
//         visibility|pagehide; docs/adr/1511-*.md).
//   autoframes  runtime/tests/browser/auto_frames.bas: how often automatic frames are shown, and which
//         of them are drawn (autoFrames() below; docs/adr/1066-*.md).
//   run   a program runs to its end with status 0 (run() below): the HTTP
//         programs against SSS's mock server.
//   nopromising  the page in a browser that has WebAssembly.Suspending but
//         not WebAssembly.promising (the init script deletes it), loaded with
//         no ?wasm=: it must load the Asyncify build (--wasm asyncify, the
//         build the page must report), and the case (--case, --expected)
//         must run on it (noPromising() below; docs/adr/1066-*.md).
//   keepalive  runtime/tests/browser/http_keepalive.bas: a POST with a small
//         body is sent with keepalive: true, one over 64 KiB without it
//         (keepalive() below; docs/adr/1067-*.md).
//   gallery  the Pages site's front page (scripts/web-site-test.sh; docs/adr/1550-*.md):
//         with no page parameter it stays and lists SSS as the hero with a link
//         to apps/sss/ that loads (gallery() below). The URL is used as given.
//   redirect  an old-style SSS link, the site's root with page parameters
//         (--url has ?args=..., the harness adds ?wasm=): it must end up at
//         apps/sss/ with every parameter, the page must start, its saves must
//         keep the databases of the site's root, and a link with only a
//         fragment must go to apps/sss/ with the fragment (redirect() below).
//   touchoff  with --touch 1 and ?touch=0 in the URL: a touch screen shows no touch controls and
//         the screen is not placed to leave them room (touchOff() below).
//   keyboard  runtime/tests/browser/typed.bas, which names no touch controls. With --touch 1, on a
//         phone's screen: it is typed to through the phone's keyboard and its key bar
//         (scripts/web-test-keyboard.mjs; docs/adr/1779-*.md); without, nothing of them is there
//   ask   runtime/tests/browser/ask.bas: INPUT on a text page, an image and in a program that uses _DISPLAY is
//         answered with keys or, with --touch 1, by the phone's keyboard; the text cursor is in view while it
//         waits (scripts/web-test-keyboard.mjs; docs/adr/1599-*.md)
//   line  runtime/tests/browser/ask_line.bas and ask_console.bas: the line of console input in the page, on a
//         computer or, with --touch 1, on a phone (scripts/web-test-keyboard.mjs; docs/adr/1830-*.md)
//   text  runtime/tests/browser/long_text.bas: much console text, and programs that print for ever
//         (scripts/web-test-text.mjs, with --kind rows|cut|line|near|wide|endless|endline; docs/adr/1842-*.md)
//   box   _MESSAGEBOX, a box in the page (scripts/web-test-box.mjs, with --kind keys|page|line; docs/adr/1692-*.md)
//   field  _INPUTBOX$ and _COLORCHOOSERDIALOG, a box with a field (scripts/web-test-field.mjs, with --kind desktop|page; docs/adr/1904-*.md)
//   keyswitch  with --touch 1: typed.bas with a pad and a button for the keyboard
//   resize  runtime/tests/browser/resize.bas: the sizes that a program with $RESIZE:ON gets when the page's changes
//         (scripts/web-test-resize.mjs; docs/adr/1701-*.md)
//   qtrek  without --touch: the game's screens and keys, and its high score after a reload
//         (pinned() and qtrekHighScore() below).
//   revolution  the quiz of the gallery with the keys of a computer or, with --touch 1, by a phone's keyboard,
//         and the silence and the length of its waits (scripts/web-test-revolution.mjs; docs/adr/1899-*.md)
//   deepcable, qtrek, mars-rescue  with --touch 1: the game played by touch on the on-screen
//         keys of its manifest entry (scripts/web-test-touch-keys.mjs; docs/adr/1668-*.md), in
//         landscape and in portrait. --mutate 1 rotates the buttons' key codes and swaps the
//         d-pad's directions in the page's config before it loads, and --expect-fail 1 makes
//         the check pass only when the run fails: a wrong mapping must be found.
//   --report FILE  after the check, what a program that ended left behind, as JSON: its output, stderr, exit
//         status, whether it played audio, and the canvas's size and SHA-256; for one still running, only that (scripts/web-kit-test.sh
//         compares two builds of a program by it).
// Prints one line per finding; exits 0 when the check passes.
import { readFileSync, writeFileSync } from 'node:fs';
import { Browser, sleep, until } from './web-cdp.mjs';
import { keepFaults, keepHook } from './web-test-keep.mjs';
import { keptOps, opsHook } from './web-test-ops.mjs';
import { VIEW, ask, desktop, keyboard, keySwitch, line } from './web-test-keyboard.mjs';
import { text } from './web-test-text.mjs';
import { box } from './web-test-box.mjs';
import { field } from './web-test-field.mjs';
import { COST, resizes } from './web-test-resize.mjs';
import { revolution } from './web-test-revolution.mjs';
import { SOUND_HOOK, STILL_CLOCK, qbasicSound, sound } from './web-test-sound.mjs';
import { ARGS as KEY_ARGS, KEY_GAMES, keyTouch } from './web-test-touch-keys.mjs';

const opt = {};
for (let i = 2; i < process.argv.length; i += 2)
  opt[process.argv[i].replace(/^--/, '')] = process.argv[i + 1];
for (const k of ['chrome', 'url', 'wasm', 'check'])
  if (!opt[k]) {
    console.error('usage: web-test.mjs --chrome BIN --url URL --wasm jspi|asyncify --check case|earlykeys|title|icon|clipboard|touch|pads|touchoff|keyboard|ask|line|text|box|field|keyswitch|resize|sss|deepcable|artillery|qtrek|mars-rescue|revolution|sssnet|persist|keep|ops|hidden|autoframes|run|sound|qbasicsound|nopromising|keepalive|gallery|redirect [--case F] [--expected F] [--shot F] [--touch 1] [--mutate 1 [--expect-fail 1]] [--compare F [--ignore RE]] [--name N] [--other URL] [--report F]');
    process.exit(2);
  }
const touch = opt.touch === '1' || opt.check === 'touch';
// a gallery keyboard game played on its on-screen keys (scripts/web-test-touch-keys.mjs)
const keyTouchGame = opt.touch === '1' && KEY_GAMES.includes(opt.check);
const expectFail = opt['expect-fail'] === '1';
// the page's config with a wrong touch mapping: the buttons' codes rotated by one place and the
// d-pad's directions swapped, set before the page's own scripts run
const MUTATE_HOOK = `(() => { let v; Object.defineProperty(window, 'qbrtConfig', { configurable: true, get: () => v, set: (x) => {
  const t = x && x.touch; if (t) { const c = t.buttons.map((b) => b.code); t.buttons.forEach((b, i) => { b.code = c[(i + 1) % c.length]; });
    t.dpad = { up: 'ArrowDown', down: 'ArrowUp', left: 'ArrowRight', right: 'ArrowLeft' }; } v = x; } }); })()`;
// a phone in landscape and in portrait, CSS pixels
const PHONE = [844, 390], PORTRAIT = [390, 844];

const what = (opt.name || (opt.check !== 'touch' && opt.case ? opt.case.replace(/.*\//, '').replace(/\.bas$/, '') : opt.check)) +
  (touch && opt.check !== 'touch' ? ' (touch)' : '');
const logs = [];
const say = (s) => console.log(`web-test ${what} ${opt.wasm}: ${s}`);
let failed = false, fails = 0;
const fail = (s) => { failed = true; fails++; say('FAIL ' + s); };

async function resize(page) {
  const on = { eval: (e) => page.eval(e), size: (width, height) => page.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false }),
    key: async (k) => { const code = (/\d/.test(k) ? 'Digit' : 'Key') + k.toUpperCase(); await page.key('keyDown', code, k); await page.key('keyUp', code, k); },
    click: async (x, y) => { await page.mouse('mousePressed', x, y, 'left', { buttons: 1 }); await sleep(50); await page.mouse('mouseReleased', x, y, 'left'); } };
  say('told ' + await resizes(on, fail));
  for (const k of '1234') {
    await on.key(k);
    await sleep(300);
    say('a frame of ' + await page.eval(COST));
  }
}

// After the tables below are defined: see the end of the file.
async function main() {
  const b = await Browser.launch(opt.chrome, { log: (s) => logs.push(s) });
  try {
    // the request log (#503) and the synthetic gamepads (#717) are installed
    // before the page's own scripts run, in the document that is loaded
    // (sssnet: the page's requests to other origins; keepalive: every one,
    // with the init's keepalive flag and the body's size in bytes)
    const recordAll = opt.check === 'keepalive';
    const hook = opt.check === 'hidden' || opt.check === 'autoframes' ? HIDDEN_HOOK : opt.check === 'keep' ? keepHook(opt.kind) : opt.check === 'ops' ? opsHook() : opt.check === 'pads' ? FAKE_PADS : opt.check === 'box' ? FAKE_PADS + ';' + SOUND_HOOK : opt.check === 'field' ? FAKE_PADS + ';' + VIEW : opt.check === 'revolution' ? VIEW + ';' + SOUND_HOOK : opt.check === 'clipboard' ? CLIPBOARD_HOOK : ['sound', 'qbasicsound'].includes(opt.check) ? (opt.kind === 'still' ? STILL_CLOCK : '') + SOUND_HOOK : ['keyboard', 'keyswitch', 'ask', 'line'].includes(opt.check) ? VIEW : opt.check !== 'sssnet' && !recordAll ? undefined : `(() => { const f = window.fetch; window.qbFetches = [];
        window.fetch = (...a) => { const i = a[1] || {}; const e = { url: String(a[0]), method: i.method || 'GET', state: 'pending',
            keepalive: !!i.keepalive, bytes: i.body ? i.body.byteLength : 0 };
          if (!${recordAll} && new URL(e.url, location.href).origin === location.origin) return f.apply(window, a);
          window.qbFetches.push(e);
          return f.apply(window, a).then((r) => { e.state = 'ok'; return r; }, (x) => { e.state = 'rejected ' + x.name; throw x; }); }; })()`;
    // nopromising: a browser with Suspending but not promising, and no ?wasm=
    const nopromising = opt.check === 'nopromising';
    const init = nopromising ? 'delete WebAssembly.promising' : keyTouchGame && opt.mutate === '1' ? MUTATE_HOOK : hook;
    const extra = keyTouchGame && KEY_ARGS[opt.check] ? '&args=' + encodeURIComponent(KEY_ARGS[opt.check]).replace(/%20/g, '+') : '';
    const url = nopromising || opt.check === 'gallery' ? opt.url : opt.url + (opt.url.includes('?') ? '&' : '?') + 'wasm=' + opt.wasm + extra;
    // the text's limit is a phone's only when the page finds one as it loads
    const early = touch && opt.check === 'text';
    const page = await b.page(early ? 'about:blank' : url, init);
    if (touch)
      await page.touchScreen(...(opt.check === 'case' ? [] : PHONE));
    if (early)
      await page.send('Page.navigate', { url });
    if (opt.check === 'redirect')
      await settled(page, `location.pathname.endsWith('/apps/sss/')`, 'the old link to reach apps/sss/');
    if (opt.check !== 'gallery' && opt.check !== 'ops')
      await begin(page, opt.check === 'icon' ? noFavicon : opt.check === 'title' ? otherTitle : undefined);

    if (opt.check === 'case')
      await runCase(page);
    else if (opt.check === 'nopromising')
      await noPromising(page);
    else if (opt.check === 'keepalive')
      await keepalive(page);
    else if (opt.check === 'earlykeys')
      await earlyKeys(page);
    else if (opt.check === 'title')
      await title(page);
    else if (opt.check === 'icon')
      await icon(page);
    else if (opt.check === 'clipboard')
      await clipboard(page);
    else if (opt.check === 'pads')
      await pads(page);
    else if (opt.check === 'touch')
      await touchPad(page);
    else if (opt.check === 'sss')
      await sss(page);
    else if (opt.check === 'touchoff')
      await touchOff(page);
    else if (['keyboard', 'keyswitch', 'ask', 'line'].includes(opt.check))
      await (opt.check === 'ask' ? ask : opt.check === 'line' ? line : opt.check === 'keyswitch' ? keySwitch : touch ? keyboard : desktop)(page, { say, fail,
        shot: opt.shot && ((label) => shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`))) }, touch);
    else if (opt.check === 'resize')
      await resize(page);
    else if (opt.check === 'box')
      await box(page, { say, fail, begin, kind: opt.kind, shot: opt.shot && ((label) => shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`))) }, touch);
    else if (opt.check === 'field')
      await field(page, { say, fail, logs, kind: opt.kind, shot: opt.shot && ((label) => shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`))) }, touch);
    else if (opt.check === 'text')
      await text(page, { say, fail, kind: opt.kind, url: (args) => opt.url + '?args=' + args + '&wasm=' + opt.wasm }, touch);
    else if (keyTouchGame)
      await keyTouch(page, opt.check, { say, fail, opt, sizes: { landscape: PHONE, portrait: PORTRAIT },
        shot: opt.shot && ((label) => shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`))) });
    else if (opt.check === 'revolution')
      await revolution(page, { say, fail, shot: opt.shot && ((label) => shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`))) }, touch);
    else if (opt.check === 'deepcable')
      await deepcable(page);
    else if (opt.check === 'artillery')
      await artillery(page);
    else if (opt.check in PINNED)
      await pinned(page, opt.check);
    else if (opt.check === 'sssnet')
      await sssNet(page);
    else if (opt.check === 'persist')
      await persist(page);
    else if (opt.check === 'keep')
      await keepFaults(b, page, { kind: opt.kind, runs: opt.expected && runsOf(opt.expected), say, fail, begin, ended,
        url: (args) => opt.url.replace(/args=.*/, 'args=' + args) + '&wasm=' + opt.wasm });
    else if (opt.check === 'ops')
      await keptOps(page, { kind: opt.kind, seed: +(opt.seed || 1), batches: +(opt.batches || 600), seconds: +(opt.seconds || 60), begin, say, fail });
    else if (opt.check === 'hidden')
      await hidden(page);
    else if (opt.check === 'autoframes')
      await autoFrames(page);
    else if (opt.check === 'run')
      await run(page);
    else if (opt.check === 'qbasicsound')
      await qbasicSound(page, { say, fail });
    else if (opt.check === 'sound')
      await sound(page, { say, fail, begin, kind: opt.kind });
    else if (opt.check === 'gallery')
      await gallery(page);
    else if (opt.check === 'redirect')
      await redirect(page);
    else
      throw new Error('no check ' + opt.check);

    if (opt.report)
      writeFileSync(opt.report, JSON.stringify(await report(page), null, 1) + '\n');
    if (opt.shot && !(touch && ['sss', 'keyboard'].includes(opt.check)) && !keyTouchGame) {
      const png = await page.send('Page.captureScreenshot', { format: 'png' });
      writeFileSync(opt.shot, Buffer.from(png.data, 'base64'));
    }
    page.close();
  } catch (e) {
    fail(e.message);
  } finally {
    await b.close();
  }
  if (expectFail) {
    say(failed ? 'failed, as a wrong mapping must' : 'FAIL passed with a wrong mapping');
    process.exit(failed ? 0 : 1);
  }
  if (failed && logs.length)
    console.log(logs.slice(-20).map((l) => '  ' + l).join('\n'));
  say(failed ? 'failed' : `passed (${b.version.Browser})`);
  process.exit(failed ? 1 : 0);
}

// --report: what the program left behind
function report(page) {
  return page.eval(`(async () => {
    const p = qbrtPage;
    if (p.phase !== 'ended')
      return { phase: p.phase };
    const c = document.getElementById('canvas');
    const px = c.width && c.height ? c.getContext('2d').getImageData(0, 0, c.width, c.height).data : new Uint8Array();
    const sum = [...new Uint8Array(await crypto.subtle.digest('SHA-256', px))].map((b) => b.toString(16).padStart(2, '0')).join('');
    return { phase: p.phase, output: p.output, errors: p.errors, exitCode: p.exitCode, audio: Module.qbrtState().audioEnd > 0, canvas: [c.width, c.height, sum] };
  })()`);
}

// Waits for expr to be truthy in a page that is navigating: an evaluation
// that fails because the document went away is tried again.
function settled(page, expr, what) {
  return until(what, async () => {
    try {
      return await page.eval(expr);
    } catch {
      return false;
    }
  }, 30000);
}

// Waits for the page to load its build, then starts the program as a person
// would: a click on the overlay; before(page) runs just before that.
async function begin(page, before) {
  await until('the page to be ready', () => page.eval(`window.qbrtPage && (qbrtPage.phase === 'ready' || qbrtPage.phase === 'error')`), 60000);
  const p0 = await page.eval('qbrtPage');
  if (p0.phase === 'error')
    throw new Error('the page failed: ' + p0.errors);
  if (p0.mechanism !== opt.wasm)
    fail(`the page loaded ${p0.mechanism}, not ${opt.wasm}`);
  if (before)
    await before(page);
  // the user's gesture: a click on the overlay, or a tap on a touch screen
  if (touch) {
    await page.finger('start', 0, 5, 5);
    await page.finger('end', 0);
  } else {
    await page.mouse('mousePressed', 5, 5, 'left', { buttons: 1 });
    await page.mouse('mouseReleased', 5, 5, 'left');
  }
  await until('the program to run', () => page.eval(`qbrtPage.phase !== 'ready'`));
}

// Waits for the program to end; returns the page's report.
async function ended(page, ms = 60000) {
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), ms);
  return page.eval(`({ ...qbrtPage, storage: Module.qbrtState().storage &&
    { state: Module.qbrtState().storage.state, error: Module.qbrtState().storage.error } })`);
}

// The "--- run N" sections of an expected output.
function runsOf(path) {
  const sections = [];
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    if (/^--- run +\d+ *$/.test(line))
      sections.push('');
    else if (sections.length && line !== '')
      sections[sections.length - 1] += line + '\n';
  }
  if (sections.length < 2)
    throw new Error(path + ' has no "--- run N" sections');
  return sections;
}

// persist: the program (conformance/files_persist.bas, built with --args once
// and its directory under a kept one, or runtime/tests/browser/start_dir.bas,
// which saves in the directory the page starts in, or keep_files.bas there,
// which saves beside the program too) is loaded once per "--- run N" section
// of its blessed output, the page reloaded in between, in one browser
// profile: load N must print section N, which qb64pe printed for the Nth run
// over the files the runs before left.
async function persist(page) {
  const sections = runsOf(opt.expected);
  // the loads: [page, run]; with --other URL (the same build under another
  // directory of the same origin), that page is loaded after the first run
  // and must start afresh with run 1, and the first page then goes on with
  // run 2: each page directory keeps its own files
  const url = (u) => u + (u.includes('?') ? '&' : '?') + 'wasm=' + opt.wasm;
  const loads = sections.map((_, i) => [opt.url, i]);
  if (opt.other)
    loads.splice(1, 0, [opt.other, 0]);
  for (let i = 0; i < loads.length; i++) {
    const [at, n] = loads[i];
    if (i > 0) {
      await page.send('Page.navigate', { url: url(at) });
      await begin(page);
    }
    const p = await ended(page);
    const which = `load ${i + 1} (${new URL(at).pathname})`;
    if (p.storage?.state !== 'persistent')
      fail(`${which}: the files are not kept: ${JSON.stringify(p.storage)}`);
    if (p.output !== sections[n]) {
      fail(`${which} printed other than run ${n + 1} of ${opt.expected}`);
      console.log('--- page\n' + p.output + '--- blessed\n' + sections[n] + '---');
    }
    if (p.exitCode !== 0 || p.errors)
      fail(`${which}: exit status ${p.exitCode}, stderr ${p.errors}`);
    await until('the files to be written back', () => page.eval('Module.qbrtStorageIdle()'), 30000);
  }
  say(`${loads.length} loads, each printed its run` + (opt.other ? '; the other page directory started afresh' : ''));
}

// The page's own hiding, emulated in the page before its scripts run: a
// hidden document reports visibilityState 'hidden' and gets no animation
// frames (a callback requested before or while it is hidden is held until it
// is shown), as MDN and the Page Visibility API describe. Headless Chrome has
// no way to hide a tab (it reports 'visible' whatever the DevTools protocol
// does to its focus or lifecycle), so the events the page listens to are
// dispatched by hand: 'visibility' is visibilitychange, 'pagehide' is
// pagehide followed by pageshow with persisted set.
const HIDDEN_HOOK = `(() => {
  const raf = window.requestAnimationFrame.bind(window);
  const q = window.qbHid = { hidden: false, held: [], heldCalls: 0 };
  window.requestAnimationFrame = (cb) => {
    if (q.hidden)
      q.heldCalls++;
    return raf((t) => { if (q.hidden) q.held.push(() => cb(t)); else cb(t); });
  };
  Object.defineProperty(document, 'visibilityState', { get: () => (q.hidden ? 'hidden' : 'visible'), configurable: true });
  Object.defineProperty(document, 'hidden', { get: () => q.hidden, configurable: true });
  q.hide = (kind) => {
    if (kind === 'pagehide') {
      window.dispatchEvent(new PageTransitionEvent('pagehide', { persisted: true }));
    } else {
      q.hidden = true;
      document.dispatchEvent(new Event('visibilitychange'));
    }
  };
  q.show = (kind) => {
    q.hidden = false;
    if (kind === 'pagehide')
      window.dispatchEvent(new PageTransitionEvent('pageshow', { persisted: true }));
    else
      document.dispatchEvent(new Event('visibilitychange'));
    for (const f of q.held.splice(0))
      raf(f);
  };
})()`;

// hidden: /tmp/qbrt_hidden (docs/adr/1511-*.md) is absent while the page is
// shown, appears when it is hidden (--kind visibility or pagehide) while the
// program, which waits for an animation frame at each _DISPLAY, goes on
// running with no animation frame given, and is gone when it is shown again;
// the program's own view of the file is its blessed output.
async function hidden(page) {
  const kind = opt.kind || 'visibility';
  const exists = () => page.eval(`Module.qbrtFS.analyzePath('/tmp/qbrt_hidden').exists`);
  const out = (s) => page.eval(`qbrtPage.output.includes(${JSON.stringify(s)}) || qbrtPage.phase !== 'running'`);
  await until('the first line', () => out('start: none'));
  if (await exists())
    fail('/tmp/qbrt_hidden exists while the page is shown');
  await page.eval(`qbHid.hide(${JSON.stringify(kind)})`);
  await until('the file to appear', exists, 5000, 10);
  await until('the program to step while hidden', () => out('stepping while hidden'), 10000);
  const held = await page.eval('qbHid.heldCalls');
  if (kind === 'visibility' && held)
    fail(`${held} animation frames were requested while the page was hidden`);
  if (!(await exists()))
    fail('/tmp/qbrt_hidden went while the page was hidden');
  await page.eval(`qbHid.show(${JSON.stringify(kind)})`);
  await until('the file to go', async () => !(await exists()), 5000, 10);
  await endsWithExpected(page);
  say(`the file came with the hiding (${kind}), the program kept stepping, the file went with the showing`);
}

// autoframes: a text page that does not change is shown at most every 16 ms and drawn once. A key that changes
// it (its text, or only the last or the first pixel), a canvas whose content the browser dropped, with an event
// for it or while the page was hidden (HIDDEN_HOOK), and a _DISPLAY frame in between are each drawn.
async function autoFrames(page) {
  const now = () => page.eval(`(() => { const s = Module.qbrtState(), c = document.getElementById('canvas');
    return { at: performance.now(), frames: s.frames, drawn: s.drawn, phase: qbrtPage.phase,
      look: Array.from(c.getContext('2d').getImageData(0, 0, c.width, c.height).data).join() }; })()`);
  const past = async (what, drawn, frames) => {
    await until(what, () => page.eval(`Module.qbrtState().drawn >= ${drawn} && Module.qbrtState().frames >= ${frames} || qbrtPage.phase !== 'running'`), 20000, 10);
    const s = await now();
    if (s.phase !== 'running' || s.drawn < drawn)
      fail(`${what}: ${s.drawn} frames drawn, not ${drawn}; the program is ${s.phase}`);
    return s;
  };
  const key = async (k, code) => {
    await page.key('keyDown', code, k);
    await page.key('keyUp', code, k);
    await until('the key ' + k, () => page.eval(`qbrtPage.output.includes('done ${k}') || qbrtPage.phase !== 'running'`), 20000, 10);
  };
  // the first frames can come before the program has written its text
  await until('the program', () => page.eval(`qbrtPage.output.includes('ready')`));
  const f = await page.eval('Module.qbrtState().frames');
  const a = await past('the page', 1, f + 5), b = await past('60 more frames', a.drawn, a.frames + 60);
  if (b.drawn !== a.drawn || b.look !== a.look)
    fail(`${b.drawn - a.drawn} of ${b.frames - a.frames} frames were drawn though nothing changed`);
  if (b.frames - a.frames > (b.at - a.at) / 16 + 2)
    fail(`${b.frames - a.frames} frames in ${Math.round(b.at - a.at)} ms, more than one every 16 ms`);
  await key('a', 'KeyA');
  const c = await past('the changed page', b.drawn + 1, b.frames);
  if (c.look === b.look)
    fail('the changed page is not on the canvas');
  const drop = `{ const c = document.getElementById('canvas'); c.getContext('2d').clearRect(0, 0, c.width, c.height); }`;
  let d = c;
  for (const [what, js] of [
    ['with contextrestored', `${drop} document.getElementById('canvas').dispatchEvent(new Event('contextrestored'))`],
    ['while the page was hidden', `qbHid.hide('visibility'); ${drop} qbHid.show('visibility')`],
    ['before pageshow', `qbHid.hide('pagehide'); ${drop} qbHid.show('pagehide')`]]) {
    await page.eval(`(() => { ${js}; })()`);
    d = await past('the canvas after its content was dropped ' + what, d.drawn + 1, d.frames);
    if (d.look !== c.look)
      fail('the page is not on the canvas again after its content was dropped ' + what);
  }
  await key('d', 'KeyD');
  const e = await past('the page after a _DISPLAY frame', d.drawn + 2, d.frames + 2);
  if (e.look !== c.look)
    fail('the canvas has the _DISPLAY frame, not the page after it');
  await key('p', 'KeyP');
  let g = await past('the graphics page', e.drawn + 1, e.frames + 5);
  for (const [k, code, what] of [['l', 'KeyL', 'last'], ['f', 'KeyF', 'first']]) {
    await key(k, code);
    const n = await past(`the page with a changed ${what} pixel`, g.drawn + 1, g.frames);
    if (n.look === g.look)
      fail(`the changed ${what} pixel is not on the canvas`);
    g = n;
  }
  await page.key('keyDown', 'KeyQ', 'q');
  await page.key('keyUp', 'KeyQ', 'q');
  const p = await ended(page);
  if (p.exitCode !== 0 || p.errors)
    fail(`the program ended with status ${p.exitCode}: ${p.errors}`);
  say(`${b.frames - a.frames} automatic frames in ${Math.round(b.at - a.at)} ms, none drawn; ${g.drawn} of ${g.frames} drawn in all`);
}

// earlykeys: 600 taps go to the page while the program (runtime/tests/browser/early_keys.bas)
// waits without reading input, as fast as DevTools sends them. Every one waits in the page's key queue
// (the queue once stopped taking events at 1024, 512 taps, and its taps after that were lost, where
// qb64pe's buffers keep all 1200 codes), and the program, told by the file "go", reads them all and
// prints what it got; the queue must be empty by then (docs/adr/1670-*.md).
async function earlyKeys(page) {
  await until('ready in /app', () => page.eval(`Module.qbrtFS.analyzePath('/app/ready').exists || qbrtPage.phase !== 'running'`), 30000, 10);
  for (let i = 0; i < 600; i++) {
    await page.key('keyDown', 'KeyA', 'a');
    await page.key('keyUp', 'KeyA', 'a');
  }
  const queued = await page.eval('qbrtWeb.events.length');
  await page.eval(`Module.qbrtFS.writeFile('/app/go', '')`);
  await endsWithExpected(page);
  const left = await page.eval('qbrtWeb.events.length');
  if (left)
    fail(`${left} events are still in the key queue after the program read its keys`);
  say(`600 taps waited in the queue (${queued} events there when the program was let go) and were all read`);
}

// The titles of the expected file (qb64pe's output), one per line.
const titles = () => readFileSync(opt.expected, 'utf8').split('\n').slice(0, 3);

async function otherTitle(page) {
  const t = await page.eval('document.title');
  if (titles().includes(t))
    fail('the page has the title before the program runs: ' + JSON.stringify(t));
}

// title: after the program's first _TITLE the page's title is the first line of the expected file,
// after its second, which waits for the file "go", the second line, and after its third, which waits
// for "go2", the third, empty line; the program's output must equal the file too.
async function title(page) {
  const want = titles();
  const check = async (n) => {
    const t = await page.eval('document.title');
    if (t !== want[n - 1])
      fail(`_TITLE call ${n}: the page's title is ${JSON.stringify(t)}, not ${JSON.stringify(want[n - 1])}`);
  };
  const ready = (f) => until(f + ' in /app', () => page.eval(`Module.qbrtFS.analyzePath('/app/${f}').exists || qbrtPage.phase !== 'running'`), 30000, 10);
  await ready('ready');
  await check(1);
  await page.eval(`Module.qbrtFS.writeFile('/app/go', '')`);
  await ready('ready2');
  await check(2);
  await page.eval(`Module.qbrtFS.writeFile('/app/go2', '')`);
  await endsWithExpected(page);
  await check(3);
  if (!failed)
    say(`the page's title followed _TITLE: ${JSON.stringify(want)}`);
}

// The page's favicon: how many icon links there are and the first one's type and pixels, decoded
// by the browser, in the form runtime/tests/browser/icon.bas prints an image: "icon W H", then a
// line of ARGB pixels for each row.
function favicon(page) {
  return page.eval(`(async () => {
    const l = document.querySelectorAll("link[rel~='icon']");
    if (!l.length)
      return { links: 0 };
    const im = new Image();
    im.src = l[0].href;
    await im.decode();
    const c = document.createElement('canvas');
    c.width = im.naturalWidth;
    c.height = im.naturalHeight;
    const ctx = c.getContext('2d');
    ctx.drawImage(im, 0, 0);
    const d = ctx.getImageData(0, 0, c.width, c.height).data;
    let text = 'icon ' + c.width + '  ' + c.height + ' \\n';
    for (let i = 0; i < d.length; i += 4)
      text += ' ' + [d[i + 3], d[i], d[i + 1], d[i + 2]].map((v) => v.toString(16).padStart(2, '0')).join('').toUpperCase() +
        ((i / 4 + 1) % c.width ? '' : '\\n');
    return { links: l.length, type: l[0].type, png: l[0].href.startsWith('data:image/png;base64,'), text };
  })()`);
}

async function noFavicon(page) {
  const f = await favicon(page);
  if (f.links)
    fail('the page has a favicon before the program runs: ' + JSON.stringify(f));
}

// icon: after the program's first _ICON the page has one favicon with that image's pixels, and
// after its second, which waits for the file "go", still one, with the second image's; the pixels
// are those of the expected file (qb64pe's output), which the program's output must equal too.
async function icon(page) {
  const want = readFileSync(opt.expected, 'utf8').split(/^(?=icon)/m);
  if (want.length !== 2)
    throw new Error(opt.expected + ' has not two icons');
  const check = async (n) => {
    const f = await favicon(page);
    if (f.links !== 1 || f.type !== 'image/png' || !f.png)
      fail(`_ICON call ${n}: not one PNG favicon: ${JSON.stringify(f)}`);
    else if (f.text !== want[n - 1]) {
      fail(`_ICON call ${n}: the favicon is not the image`);
      console.log('--- favicon\n' + f.text + '--- image\n' + want[n - 1] + '---');
    }
  };
  await until('ready in /app', () => page.eval(`Module.qbrtFS.analyzePath('/app/ready').exists || qbrtPage.phase !== 'running'`), 30000, 10);
  await check(1);
  await page.eval(`Module.qbrtFS.writeFile('/app/go', '')`);
  await endsWithExpected(page);
  await check(2);
  if (!failed)
    say('no favicon before the program, then the first image, then the second in its place');
}

// clipboard: Chrome's own system clipboard, which the check sets and reads itself with the calls
// kept from before the hook. The program must never cause a read of it (readText, read), and with
// a write refused, or no navigator.clipboard (a page not served over HTTPS), keeps its own text
// until the page has lost the focus.
const CLIPBOARD_HOOK = `(() => {
  const c = navigator.clipboard, q = window.qbClip = { reads: 0, refuse: false, noPaste: false,
    get: c.readText.bind(c), set: c.writeText.bind(c) };
  for (const name of ['readText', 'read'])
    c[name] = () => { q.reads++; return Promise.reject(new DOMException('no', 'NotAllowedError')); };
  c.writeText = (t) => q.refuse ? Promise.reject(new DOMException('no', 'NotAllowedError')) : q.set(t);
  Object.defineProperty(navigator, 'clipboard', { configurable: true, get: () => (q.missing ? undefined : c) });
  window.addEventListener('paste', (e) => { if (q.noPaste) e.stopImmediatePropagation(); });
})()`;

async function clipboard(page) {
  // a text as the program prints it: its length and its first 40 bytes
  const bytes = (s) => {
    const b = Buffer.from(s, 'latin1');
    return ` ${b.length} ` + Array.from(b.subarray(0, 40), (v) => ' ' + v.toString(16).toUpperCase()).join('');
  };
  const hex = (s) => bytes(Buffer.from(s, 'utf8').toString('latin1'));
  const js = JSON.stringify;
  const NAIVE = 'na\u{ef}ve \u{1F600}\r\ntwo', EURO = 'outside \u{20ac}\nline';
  await page.send('Browser.grantPermissions', { permissions: ['clipboardReadWrite', 'clipboardSanitizedWrite'] });
  const system = () => page.eval('qbClip.get()');
  const outside = (s) => page.eval(`qbClip.set(${js(s)})`);
  const flag = (name, v) => page.eval(`void (qbClip.${name} = ${v})`);
  const tap = async (code, key, mods = 0, vk = 0) => {
    const extra = vk ? { windowsVirtualKeyCode: vk } : {};
    await page.key('keyDown', code, key, mods, extra);
    await page.key('keyUp', code, key, mods, extra);
  };
  const chord = async (mod, code, key, vk) => {
    const [name, bit] = mod === 'ctrl' ? ['Control', 2] : ['Shift', 8];
    await page.key('keyDown', name + 'Left', name, bit);
    await tap(code, key, bit, vk);
    await page.key('keyUp', name + 'Left', name, 0);
  };
  const ctrlV = () => chord('ctrl', 'KeyV', 'v', 86);
  const shiftInsert = () => chord('shift', 'Insert', 'Insert', 45);
  const want = [];
  // the program's next lines, which must be these
  const lines = async (...next) => {
    want.push(...next);
    const got = async () => (await page.eval('qbrtPage.output')).split('\n').slice(0, -1);
    const end = Date.now() + 10000;
    let g = await got();
    while (g.length < want.length && Date.now() < end) {
      await sleep(10);
      g = await got();
    }
    g = g.slice(want.length - next.length);
    if (js(g) !== js(next))
      throw new Error(`the program printed ${js(g)}, not ${js(next)}`);
  };
  const same = async (what, w) => {
    const end = Date.now() + 3000;
    let v = await system();
    while (v !== w && Date.now() < end) {
      await sleep(20);
      v = await system();
    }
    if (v !== w)
      fail(`${what}: the system clipboard holds ${js(v)}, not ${js(w)}`);
  };

  await lines('start 0 -1 ');
  await tap('Digit1', '1');
  await lines('set 1');
  await same('after the first copy', 'copied');
  await tap('Digit2', '2');
  await lines('set 2');
  await same('after a UTF-8 text', NAIVE);
  await ctrlV();
  await lines('ctrl+v:' + hex(NAIVE));

  // another program's text: with the key, in order with the keys after it
  await outside(EURO);
  await tap('KeyR', 'r');
  await lines('read:' + hex(NAIVE));
  await ctrlV();
  await tap('KeyA', 'a');
  await lines('ctrl+v:' + hex(EURO), 'key 97 ');
  const long = 'a long line of text\n'.repeat(40000);
  await outside(long);
  await shiftInsert();
  await lines('shift+insert:' + hex(long));
  await outside('one');
  await ctrlV();
  await ctrlV();
  await lines('ctrl+v:' + hex('one'), 'ctrl+v:' + hex('one'));
  await tap('KeyI', 'i');
  await lines('image -1 ', 'after image:' + hex('one'));

  // bytes that are not UTF-8 stay the program's own
  await tap('Digit3', '3');
  await lines('set 3');
  await same('after a text that is not UTF-8', '');
  await ctrlV();
  await lines('ctrl+v:' + bytes('bytes \xff\x81'));

  // a refused copy: the program keeps its own text until the page loses the focus
  for (const how of ['refuse', 'missing']) {
    await outside('older ' + how);
    await flag(how, true);
    await tap('Digit1', '1');
    await lines('set 1');
    await ctrlV();
    await lines('ctrl+v:' + hex('copied'));
    await same('after a copy with ' + how, 'older ' + how);
    await page.eval(`(window.dispatchEvent(new Event('blur')), window.dispatchEvent(new Event('focus')), 0)`);
    await ctrlV();
    await lines('ctrl+v:' + hex('older ' + how));
    await flag(how, false);
  }

  // a paste event that comes 60 ms after its key, while the program polls: the key waits for it
  await page.key('keyDown', 'ControlLeft', 'Control', 2);
  await page.eval(`(async () => {
    const init = { ctrlKey: true, code: 'KeyV', key: 'v', cancelable: true, bubbles: true };
    window.dispatchEvent(new KeyboardEvent('keydown', init));
    window.dispatchEvent(new KeyboardEvent('keyup', init));
    await new Promise((r) => setTimeout(r, 60));
    const clipboardData = new DataTransfer();
    clipboardData.setData('text/plain', 'late');
    window.dispatchEvent(new ClipboardEvent('paste', { clipboardData, bubbles: true }));
  })()`);
  await page.key('keyUp', 'ControlLeft', 'Control', 0);
  await lines('ctrl+v:' + hex('late'));

  // a browser that sends no paste event: the key still comes
  await outside('not pasted');
  await flag('noPaste', true);
  await ctrlV();
  await lines('ctrl+v:' + hex('late'));
  await flag('noPaste', false);

  // the keys left to the browser, and only those: [ctrl, shift, alt, meta, code, key], left?
  const keys = [[[1, 0, 0, 0, 'KeyV', 'v'], true], [[1, 1, 0, 0, 'KeyV', 'V'], true], [[0, 0, 0, 1, 'KeyV', 'v'], true],
    [[1, 0, 0, 0, 'Period', 'v'], true], [[1, 0, 0, 0, 'KeyV', '\u{43c}'], true], [[0, 1, 0, 0, 'Insert', 'Insert'], true],
    [[1, 0, 0, 0, 'KeyV', 'k'], false], [[1, 0, 1, 0, 'KeyV', 'v'], false], [[0, 0, 0, 0, 'KeyV', 'v'], false],
    [[1, 0, 0, 0, 'KeyC', 'c'], false], [[1, 0, 0, 0, 'Insert', 'Insert'], false], [[0, 0, 0, 0, 'Insert', 'Insert'], false]];
  const left = await page.eval(`(() => {
    const queue = qbrtWeb.events;
    qbrtWeb.events = [];
    const r = ${js(keys.map((k) => k[0]))}.map(([ctrlKey, shiftKey, altKey, metaKey, code, key]) => {
      const e = new KeyboardEvent('keydown', { ctrlKey: !!ctrlKey, shiftKey: !!shiftKey, altKey: !!altKey, metaKey: !!metaKey,
        code, key, cancelable: true, bubbles: true });
      window.dispatchEvent(e);
      return !e.defaultPrevented;
    });
    qbrtWeb.events = queue;
    return r;
  })()`);
  keys.forEach(([k, w], i) => {
    if (left[i] !== w)
      fail(`the key ${js(k)} is ${left[i] ? '' : 'not '}left to the browser`);
  });

  const reads = await page.eval('qbClip.reads');
  if (reads)
    fail(`the system clipboard was read ${reads} times without a paste`);
  await tap('KeyQ', 'q');
  const p = await ended(page);
  if (p.exitCode !== 0 || p.errors)
    fail(`exit status ${p.exitCode}, stderr ${p.errors}`);
  if (!failed)
    say('copies reached the system clipboard, pastes came with their keys, and it was never read otherwise');
}

// run: the program runs to its end with status 0 and nothing on stderr; with
// --compare FILE its output must equal FILE's, leaving out the lines that
// match --ignore REGEX in both.
async function run(page) {
  const p = await ended(page, 120000);
  if (p.exitCode !== 0 || p.errors)
    fail(`exit status ${p.exitCode}, stderr ${p.errors}`);
  if (opt.compare) {
    const ignore = opt.ignore ? new RegExp(opt.ignore) : null;
    const keep = (s) => s.split('\n').filter((l) => !ignore || !ignore.test(l)).join('\n');
    const want = readFileSync(opt.compare, 'utf8');
    if (keep(p.output) !== keep(want)) {
      fail('the output differs from ' + opt.compare);
      console.log('--- page\n' + p.output + '--- ' + opt.compare + '\n' + want + '---');
    } else if (ignore) {
      // the lines not compared, for the record
      for (const l of p.output.split('\n').filter((x) => ignore.test(x)))
        console.log('  | ' + l);
    }
  }
  if (!opt.compare || failed)
    console.log(p.output.split('\n').map((l) => '  | ' + l).join('\n'));
}

// nopromising: begin() already required the page to report opt.wasm
// (asyncify) with no ?wasm=; the build it loaded, the page's own report and
// the program's output must agree.
async function noPromising(page) {
  const d = await page.eval(`({ has: typeof WebAssembly.promising, suspending: typeof WebAssembly.Suspending,
    mech: document.getElementById('mech').textContent, jspiDetected: qbrtPage.jspiDetected,
    scripts: performance.getEntriesByType('resource').map((r) => r.name).filter((n) => /\\/(jspi|asyncify)\\//.test(n)) })`);
  if (d.has !== 'undefined' || d.suspending !== 'function')
    fail(`the browser is not the one this check needs: promising ${d.has}, Suspending ${d.suspending}`);
  if (d.mech !== 'asyncify' || d.jspiDetected)
    fail(`#mech says ${d.mech}, jspiDetected ${d.jspiDetected}`);
  if (!d.scripts.length || d.scripts.some((n) => !n.includes('/asyncify/')))
    fail('the loaded builds: ' + JSON.stringify(d.scripts));
  await runCase(page);
  say(`Suspending without promising: loaded ${d.scripts.map((n) => n.replace(/.*\/(\w+)\/[^/]*$/, '$1')).join(', ')}, #mech ${d.mech}`);
}

// keepalive: the program's two POSTs reach fetch with the init a small
// request gets (keepalive: true) and a request over 64 KiB does not. A
// request the browser refuses with keepalive is sent again without it, so
// a small one may appear twice, the first with the flag.
async function keepalive(page) {
  const p = await ended(page, 60000);
  if (p.exitCode !== 0 || p.errors)
    fail(`exit status ${p.exitCode}, stderr ${p.errors}`);
  const posts = (await page.eval('qbFetches')).filter((e) => e.method === 'POST');
  const small = posts.filter((e) => e.bytes > 0 && e.bytes <= 65536);
  const large = posts.filter((e) => e.bytes > 65536);
  if (!small.length || !large.length)
    fail('expected a small and a large POST: ' + JSON.stringify(posts));
  else if (!small[0].keepalive)
    fail('the small POST (' + small[0].bytes + ' bytes) had no keepalive: ' + JSON.stringify(small));
  else if (large.some((e) => e.keepalive))
    fail('the large POST (' + large[0].bytes + ' bytes) had keepalive: ' + JSON.stringify(large));
  else
    say(`small POST ${small[0].bytes} bytes: keepalive ${small[0].keepalive}; large POST ${large[0].bytes} bytes: keepalive ${large[0].keepalive}`);
}

// The page position of screen pixel (x, y): where the canvas draws it.
function screenToPage(page, x, y) {
  return page.eval(`(() => { const c = document.getElementById('canvas'), r = c.getBoundingClientRect();
    return [r.left + (${x} + 0.5) * r.width / c.width, r.top + (${y} + 0.5) * r.height / c.height]; })()`);
}

// X keysym names (the input script's) as the key a browser reports: the
// KeyboardEvent.code of the physical key, and its key value unshifted
// and shifted (the "us" layout)
const keyTable = (() => {
  const t = {
    Return: ['Enter', 'Enter'], Escape: ['Escape', 'Escape'], BackSpace: ['Backspace', 'Backspace'],
    Tab: ['Tab', 'Tab'], space: ['Space', ' '], minus: ['Minus', '-', '_'], equal: ['Equal', '=', '+'],
    bracketleft: ['BracketLeft', '[', '{'], bracketright: ['BracketRight', ']', '}'],
    backslash: ['Backslash', '\\', '|'], semicolon: ['Semicolon', ';', ':'], apostrophe: ['Quote', "'", '"'],
    grave: ['Backquote', '`', '~'], comma: ['Comma', ',', '<'], period: ['Period', '.', '>'],
    slash: ['Slash', '/', '?'], Caps_Lock: ['CapsLock', 'CapsLock'], Print: ['PrintScreen', 'PrintScreen'],
    Scroll_Lock: ['ScrollLock', 'ScrollLock'], Pause: ['Pause', 'Pause'], Insert: ['Insert', 'Insert'],
    Home: ['Home', 'Home'], Prior: ['PageUp', 'PageUp'], Delete: ['Delete', 'Delete'], End: ['End', 'End'],
    Next: ['PageDown', 'PageDown'], Right: ['ArrowRight', 'ArrowRight'], Left: ['ArrowLeft', 'ArrowLeft'],
    Down: ['ArrowDown', 'ArrowDown'], Up: ['ArrowUp', 'ArrowUp'], Num_Lock: ['NumLock', 'NumLock'],
    KP_Divide: ['NumpadDivide', '/'], KP_Multiply: ['NumpadMultiply', '*'], KP_Subtract: ['NumpadSubtract', '-'],
    KP_Add: ['NumpadAdd', '+'], KP_Enter: ['NumpadEnter', 'Enter'], KP_0: ['Numpad0', 'Insert'],
    KP_Delete: ['NumpadDecimal', 'Delete'], less: ['IntlBackslash', '<', '>'], Menu: ['ContextMenu', 'ContextMenu'],
    Control_L: ['ControlLeft', 'Control'], Shift_L: ['ShiftLeft', 'Shift'], Alt_L: ['AltLeft', 'Alt'],
    Super_L: ['MetaLeft', 'Meta'], Control_R: ['ControlRight', 'Control'], Shift_R: ['ShiftRight', 'Shift'],
    Alt_R: ['AltRight', 'Alt'], Super_R: ['MetaRight', 'Meta'],
  };
  const kp = ['End', 'ArrowDown', 'PageDown', 'ArrowLeft', 'Clear', 'ArrowRight', 'Home', 'ArrowUp', 'PageUp'];
  for (let i = 1; i <= 9; i++)
    t['KP_' + i] = ['Numpad' + i, kp[i - 1]];
  for (let i = 1; i <= 12; i++)
    t['F' + i] = ['F' + i, 'F' + i];
  const shifted = ')!@#$%^&*(';
  for (let i = 0; i <= 9; i++)
    t[String(i)] = ['Digit' + i, String(i), shifted[i]];
  for (let i = 0; i < 26; i++) {
    const c = String.fromCharCode(97 + i);
    t[c] = ['Key' + c.toUpperCase(), c, c.toUpperCase()];
  }
  return t;
})();
// DevTools modifier bits for the modifier keys
const modBit = { ShiftLeft: 8, ShiftRight: 8, ControlLeft: 2, ControlRight: 2, AltLeft: 1, AltRight: 1,
                 MetaLeft: 4, MetaRight: 4 };
// X11 buttons as DevTools mouse buttons
const buttonName = { 1: 'left', 2: 'middle', 3: 'right', 8: 'back', 9: 'forward' };
const buttonBit = { left: 1, right: 2, middle: 4, back: 8, forward: 16 };

async function runCase(page) {
  for (const l of readFileSync(opt.case, 'utf8').split('\n').filter((l) => l.startsWith("'<"))) {
    if (l.startsWith("'<x"))
      throw new Error('raw bytes cannot be typed: ' + l);
    await until('a question', () => page.eval(`qbrtPage.phase !== 'running' || qbrtPage.asks()`), 30000, 5);
    if (l.length > 3)
      await page.send('Input.insertText', { text: l.slice(3) });
    await page.key('keyDown', 'Enter', 'Enter');
    await page.key('keyUp', 'Enter', 'Enter');
  }
  const steps = readFileSync(opt.case, 'utf8').split('\n').filter((l) => l.startsWith("'> "))
    .map((l) => l.slice(3).replace(/#.*/, '').trim().split(/\s+/));
  const down = new Set();
  let pointer = [0, 0], buttons = 0;
  const mods = () => [...down].reduce((m, c) => m | (modBit[c] || 0), 0);
  const key = async (dir, name) => {
    const k = keyTable[name];
    if (!k)
      throw new Error('no key ' + name);
    const [code, plain, shifted] = k;
    if (dir === 'keyDown')
      down.add(code);
    else
      down.delete(code);
    const m = mods();
    await page.key(dir, code, (m & 8) && shifted ? shifted : plain, m);
  };
  for (let i = 0; i < steps.length; i++) {
    const [op, a, c] = steps[i];
    if (op === 'wait') {
      await until(`${a} in /app`, () => page.eval(`Module.qbrtFS.analyzePath('/app/${a}').exists || qbrtPage.phase !== 'running'`), 30000, 10);
      continue;
    }
    if (op === 'down' || op === 'tap')
      await key('keyDown', a);
    if (op === 'tap')
      await sleep(10);
    if (op === 'up' || op === 'tap')
      await key('keyUp', a);
    if (touch && (op === 'move' || op === 'press' || op === 'release' || op === 'click')) {
      // the left button as a finger: down at the pointer, moved while down
      if (op === 'move') {
        pointer = await screenToPage(page, +a, +c);
        if (buttons)
          await page.finger('move', 1, pointer[0], pointer[1]);
        else if (steps[i + 1]?.[0] !== 'press')
          throw new Error(`step ${i + 1}: a move with no finger down, not before a press, cannot be a touch`);
      } else if (+a !== 1 || op === 'click') {
        throw new Error(`step ${i + 1}: only presses and releases of button 1 can be touches`);
      } else if (op === 'press') {
        buttons = 1;
        await page.finger('start', 1, pointer[0], pointer[1]);
      } else {
        buttons = 0;
        await page.finger('end', 1);
      }
    } else if (op === 'move') {
      pointer = await screenToPage(page, +a, +c);
      await page.mouse('mouseMoved', pointer[0], pointer[1], 'none', { buttons });
    }
    if (!touch && (op === 'press' || op === 'release' || op === 'click')) {
      const n = +a;
      if (n >= 4 && n <= 7) {
        // a wheel step: one notch
        if (op !== 'release')
          await page.send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: pointer[0], y: pointer[1],
            deltaX: n === 6 ? -100 : n === 7 ? 100 : 0, deltaY: n === 4 ? -100 : n === 5 ? 100 : 0 });
      } else {
        const bn = buttonName[n];
        if (op !== 'release') {
          buttons |= buttonBit[bn];
          await page.mouse('mousePressed', pointer[0], pointer[1], bn, { buttons });
        }
        if (op === 'click')
          await sleep(10);
        if (op !== 'press') {
          buttons &= ~buttonBit[bn];
          await page.mouse('mouseReleased', pointer[0], pointer[1], bn, { buttons });
        }
      }
    }
    if (op === 'focus')
      await page.eval(`window.dispatchEvent(new FocusEvent('${a === 'in' ? 'focus' : 'blur'}'))`);
    await sleep(10);
  }
  await endsWithExpected(page);
}

// the program ends with status 0, having printed the expected file
async function endsWithExpected(page) {
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), 60000);
  const p = await page.eval('qbrtPage');
  // the page ends the last line, which END's prompt does not
  const want = readFileSync(opt.expected, 'utf8').replace(/[^\n]$/, '$&\n');
  if (p.output !== want) {
    fail('the output differs from ' + opt.expected);
    console.log('--- page\n' + p.output + '--- expected\n' + want + '---');
  }
  if (p.exitCode !== 0)
    fail(`exit status ${p.exitCode}`);
}

// The touch controls, in client coordinates: each control's centre, the
// stick's radius.
async function controls(page) {
  await until('the touch controls', () => page.eval(`!!(Module.qbrtState().touch && Module.qbrtState().touch.enabled)`));
  const r = await page.eval('Module.qbrtState().touch.rects()');
  const at = {};
  for (const k of ['a', 'b', 'x', 'y', 'back', 'start', 'stick'])
    at[k] = [Math.round(r[k].x + r[k].w / 2), Math.round(r[k].y + r[k].h / 2)];
  return { at, r, stickR: r.stickR };
}

async function tap(page, at, id = 1) {
  await page.finger('start', id, at[0], at[1]);
  await sleep(30);
  await page.finger('end', id);
  await sleep(30);
}

// The sequence runtime/tests/pads/touch.pads gives as controller events.
async function touchPad(page) {
  const { at, stickR: R } = await controls(page);
  for (const k of ['a', 'b', 'x', 'y', 'back'])
    await tap(page, at[k]);
  await page.finger('start', 1, ...at.a);
  await sleep(30);
  await page.finger('start', 2, ...at.b);
  await sleep(30);
  await page.finger('end', 1);
  await sleep(30);
  await page.finger('end', 2);
  await sleep(30);
  const [sx, sy] = at.stick;
  await page.finger('start', 3, sx, sy);
  await sleep(30);
  await page.finger('move', 3, sx + R, sy);
  await sleep(30);
  await page.finger('move', 3, sx, sy - 2 * R);
  await sleep(30);
  await tap(page, at.a, 1);
  await page.finger('end', 3);
  await sleep(30);
  await tap(page, at.start);
  await endsWithExpected(page);
}

// On a touch screen: the controls cover neither the canvas nor each other
// and lie in the viewport; the canvas takes a fair part of it.
async function touchLayout(page, label) {
  const { r } = await controls(page);
  const v = await page.eval(`(() => { const c = document.getElementById('canvas').getBoundingClientRect();
    return { w: innerWidth, h: innerHeight, c: { x: c.left, y: c.top, w: c.width, h: c.height } }; })()`);
  const meet = (p, q) => p.x < q.x + q.w && q.x < p.x + p.w && p.y < q.y + q.h && q.y < p.y + p.h;
  const keys = ['a', 'b', 'x', 'y', 'back', 'start', 'stick'];
  // the face buttons are circles: their boxes' corners may overlap
  const face = new Set(['a', 'b', 'x', 'y']);
  const touches = (k, k2) => {
    if (!face.has(k) || !face.has(k2))
      return meet(r[k], r[k2]);
    const p = r[k], q = r[k2];
    return Math.hypot(p.x + p.w / 2 - q.x - q.w / 2, p.y + p.h / 2 - q.y - q.h / 2) < (p.w + q.w) / 2;
  };
  for (const k of keys) {
    if (meet(r[k], v.c))
      fail(`${label}: the ${k} control covers the canvas`);
    if (r[k].x < 0 || r[k].y < 0 || r[k].x + r[k].w > v.w || r[k].y + r[k].h > v.h)
      fail(`${label}: the ${k} control is outside the ${v.w} by ${v.h} viewport`);
    for (const k2 of keys)
      if (k < k2 && touches(k, k2))
        fail(`${label}: the ${k} and ${k2} controls overlap`);
  }
  const share = (v.c.w * v.c.h) / (v.w * v.h);
  if (v.c.x < 0 || v.c.y < 0 || v.c.x + v.c.w > v.w + 0.5 || v.c.y + v.c.h > v.h + 0.5 || share < 0.2)
    fail(`${label}: the canvas is at ${JSON.stringify(v.c)} in ${v.w} by ${v.h}`);
  say(`${label}: ${v.w} by ${v.h}, canvas ${v.c.w.toFixed(0)} by ${v.c.h.toFixed(0)} at ${v.c.x.toFixed(0)}, ${v.c.y.toFixed(0)}` +
      ` (${(share * 100).toFixed(0)}% of the viewport), controls clear of it`);
}

// ?touch=0 on a touch screen: no controls, and the canvas takes its usual place, a whole number
// of device pixels per screen pixel (with the controls it is fitted to the part left for it)
async function touchOff(page) {
  await until('the canvas', () => page.eval(`document.getElementById('canvas').style.visibility === 'visible'`), 30000);
  const t = await page.eval(`({ on: Module.qbrtState().touch.enabled, el: !!document.querySelector('.qbrt-touch'),
    coarse: matchMedia('(pointer: coarse)').matches,
    k: document.getElementById('canvas').getBoundingClientRect().width * devicePixelRatio / document.getElementById('canvas').width })`);
  if (!t.coarse)
    fail('the page is not on a coarse pointer');
  if (t.on || t.el)
    fail(`the touch controls are on with touch=0 (enabled ${t.on}, element ${t.el})`);
  if (Math.abs(t.k - Math.round(t.k)) > 0.01)
    fail(`the canvas is ${t.k.toFixed(3)} device pixels per screen pixel: fitted to a layout, not a whole number`);
  say(`touch=0: no controls, ${t.k.toFixed(2)} device pixels per screen pixel`);
}

async function shot(page, file) {
  const png = await page.send('Page.captureScreenshot', { format: 'png' });
  writeFileSync(file, Buffer.from(png.data, 'base64'));
}

// SSS with the touch controls, in landscape then in portrait: taps on the
// stick, A, B and Start reach the pad (its queue drains: the program read
// them) on the title screen and its menu.
async function sssTouch(page) {
  for (const [label, size] of [['landscape', PHONE], ['portrait', PORTRAIT]]) {
    if (label === 'portrait') {
      await page.send('Emulation.setDeviceMetricsOverride', { width: size[0], height: size[1], deviceScaleFactor: 3, mobile: true });
      await sleep(500);
    }
    await touchLayout(page, label);
    const { at, stickR: R } = await controls(page);
    await page.finger('start', 3, ...at.stick);
    await sleep(80);
    await page.finger('move', 3, at.stick[0], at.stick[1] + R);
    await sleep(300);
    await page.finger('end', 3);
    await sleep(300);
    for (const k of ['a', 'b', 'start', 'start']) {
      await tap(page, at[k]);
      await sleep(300);
    }
    await until('the pad events to be read', () => page.eval('Module.qbrtState().padEvents.length === 0'), 5000);
    if (opt.shot)
      await shot(page, opt.shot.replace(/(\.png)?$/, `-${label}.png`));
  }
}

// gallery: the front page with no parameters stays where it is, shows SSS as
// the hero with a link to apps/sss/, and the link and the shared page code load.
async function gallery(page) {
  const url0 = new URL(opt.url);
  await until('the gallery to list its programs', () => page.eval(`!!document.documentElement && document.documentElement.dataset.ready === '1'`), 30000);
  const g = await page.eval(`({ path: location.pathname + location.search + location.hash, title: document.title,
    h1: document.querySelector('h1').textContent,
    hero: (() => { const a = document.querySelector('#featured a.play'); return a && { name: a.dataset.app, href: a.href, text: a.textContent }; })(),
    statusHidden: document.getElementById('status').hidden,
    unnamed: [...document.querySelectorAll('a')].filter((a) => !a.textContent.trim()).length,
    main: document.querySelectorAll('main').length })`);
  if (g.path !== url0.pathname + url0.search + url0.hash)
    fail(`the gallery moved to ${g.path}`);
  if (!g.hero || g.hero.name !== 'sss')
    fail('the hero is not SSS: ' + JSON.stringify(g.hero));
  else if (new URL(g.hero.href).pathname !== url0.pathname + 'apps/sss/')
    fail('the hero links to ' + g.hero.href);
  if (!g.statusHidden || g.unnamed || g.main !== 1)
    fail('the page structure: ' + JSON.stringify(g));
  // the other apps are in the grid, each linking to its own directory
  const others = await page.eval(`[...document.querySelectorAll('#list a.play')].map((a) => new URL(a.href).pathname)`);
  if (!others.length)
    fail('the grid lists no app besides the hero');
  for (const p of others) {
    if (!p.startsWith(url0.pathname + 'apps/'))
      fail('the grid links outside apps/: ' + p);
    else if ((await page.eval(`fetch(${JSON.stringify(p)}).then((r) => r.status)`)) !== 200)
      fail(p + ' does not answer 200');
  }
  // a third-party program's card names the author, links the upstream repository and the pinned
  // commit, says that QBooster compiled it, and the licence text and credits page ship with the page
  const listed = await page.eval(`fetch('apps.json').then((r) => r.json())`);
  for (const a of listed.apps.filter((x) => x.credit)) {
    const text = await page.eval(`(document.getElementById('app-${a.name}').closest('article') || {}).textContent || ''`);
    const links = await page.eval(`[...document.getElementById('app-${a.name}').closest('article').querySelectorAll('a')].map((x) => x.href)`);
    const commit = a.credit.commit || '';   // none for a program in this repository
    for (const want of [a.title, a.credit.author, 'compiled by QBooster', a.credit.changes || 'unmodified', commit.slice(0, 7)])
      if (!text.includes(want))
        fail(`${a.name}: its card lacks "${want}"`);
    for (const want of [a.credit.repo, ...(commit ? [`${a.credit.repo}/tree/${commit}`] : []), new URL(`apps/${a.name}/LICENSE.txt`, url0).href])
      if (!links.includes(want))
        fail(`${a.name}: its card does not link ${want}`);
    const lic = await page.eval(`fetch('apps/${a.name}/LICENSE.txt').then((r) => r.ok ? r.text() : 'HTTP ' + r.status)`);
    if (!/Permission is hereby granted, free of charge/.test(lic) || !lic.includes(a.licence.text.split(' Copyright ')[1] || '\0'))
      fail(`${a.name}: apps/${a.name}/LICENSE.txt is not the licence text with its copyright line: ${lic.slice(0, 60)}`);
    const cr = await page.eval(`fetch('apps/${a.name}/credits.html').then((r) => r.ok ? r.text() : 'HTTP ' + r.status)`);
    for (const want of [a.credit.author, commit, a.credit.repo, 'QBooster', a.credit.changes || ''])
      if (!cr.includes(want))
        fail(`${a.name}: credits.html lacks "${want}"`);
  }
  // a card's picture is there and says what it shows
  for (const a of listed.apps.filter((x) => x.picture)) {
    const pic = `document.getElementById('app-${a.name}').closest('article').querySelector('img')`;
    await until(a.name + "'s picture", () => page.eval(`!!${pic} && ${pic}.complete && ${pic}.naturalWidth > 0`), 10000).catch((e) => fail(e.message));
    if ((await page.eval(`(${pic} || {}).alt`)) !== a.picture.alt)
      fail(`${a.name}: its picture does not say what it shows`);
  }
  // the IDE's card says what it is not, and its licence link leads to the page with every notice (docs/adr/1767-*.md)
  for (const a of listed.apps.filter((x) => x.name === 'ide')) {
    const card = await page.eval(`(() => { const c = document.getElementById('app-ide').closest('article'); return { text: c.textContent, link: c.querySelector('.meta:last-child a').href }; })()`);
    if (!/not an official build of the QB64-PE project/.test(card.text))
      fail('ide: its card does not say that it is not an official build');
    const cr = await page.eval(`fetch(${JSON.stringify(card.link)}).then((r) => r.ok ? r.text() : 'HTTP ' + r.status)`);
    if (!/\/ide\/v\/[0-9a-f]{64}\/credits\.html$/.test(card.link) || !cr.includes('href="licenses/QB64-PE.txt"'))
      fail(`ide: the licence link of its card, ${card.link}, is not the credits: ${cr.slice(0, 60)}`);
  }
  // a program built from a repository of its own names the commit, on its card and its credits page, and
  // its licence link is at that commit (docs/adr/1773-*.md)
  for (const a of listed.apps.filter((x) => x.built)) {
    const text = await page.eval(`(document.getElementById('app-${a.name}').closest('article').querySelector('.built') || {}).textContent || ''`);
    const links = await page.eval(`[...document.getElementById('app-${a.name}').closest('article').querySelectorAll('a')].map((x) => x.href)`);
    if (!/^[0-9a-f]{40}$/.test(a.built.commit) || !text.includes(a.built.commit.slice(0, 7)))
      fail(`${a.name}: its card does not name the commit ${a.built.commit}: "${text}"`);
    for (const want of [`${a.built.repo}/tree/${a.built.commit}`, `${a.built.repo}/blob/${a.built.commit}/LICENSE`])
      if (!links.includes(want))
        fail(`${a.name}: its card does not link ${want}`);
    const cr = await page.eval(`fetch('apps/${a.name}/credits.html').then((r) => r.ok ? r.text() : 'HTTP ' + r.status)`);
    for (const want of [a.title, `${a.built.repo}/tree/${a.built.commit}`, `${a.built.repo}/blob/${a.built.commit}/LICENSE`])
      if (!cr.includes(want))
        fail(`${a.name}: credits.html lacks "${want}"`);
    if (!(await page.eval(`fetch('apps/${a.name}/config.js').then((r) => r.text())`)).includes('qbrtConfig.credits = true;'))
      fail(`${a.name}: its page does not link credits.html`);
  }
  for (const rel of g.hero ? [g.hero.href, new URL('runtime/page.js', url0).href, new URL('apps/sss/config.js', url0).href] : []) {
    const ok = await page.eval(`fetch(${JSON.stringify(rel)}).then((r) => r.status)`);
    if (ok !== 200)
      fail(`${rel} answered ${ok}`);
  }
  say(`"${g.h1}"; hero ${g.hero ? g.hero.name : 'none'} -> ${g.hero ? new URL(g.hero.href).pathname : ''}`);
}

// redirect: begin() has waited for the program page after the old-style link
// (a query with page parameters on the site's root) was followed.
async function redirect(page) {
  const want = new URL(opt.url);
  const here = await page.eval('({ path: location.pathname, search: location.search })');
  if (here.path !== want.pathname + 'apps/sss/')
    fail(`the old link ended at ${here.path}, not ${want.pathname}apps/sss/`);
  const got = new URLSearchParams(here.search);
  const wanted = new URLSearchParams(want.search);
  wanted.set('wasm', opt.wasm);
  for (const [k, v] of wanted)
    if (got.get(k) !== v)
      fail(`the parameter ${k} is '${got.get(k)}', not '${v}' (${here.search})`);
  // the saves keep the names they had when SSS's page was the site's root
  await until('the saves to be kept', () => page.eval(`Module.qbrtState().storage && Module.qbrtState().storage.state === 'persistent'`), 30000);
  const names = await page.eval(`indexedDB.databases().then((l) => l.map((d) => d.name))`);
  const root = `qbooster:${want.pathname}:files`;
  if (!names.includes(root))
    fail(`no database ${root} among ${JSON.stringify(names)}`);
  // a fragment alone (a link such as /#x) goes to SSS too, and is kept
  await page.send('Page.navigate', { url: new URL('#top', want.origin + want.pathname).href });
  const frag = await settled(page, `location.pathname.endsWith('/apps/sss/') && location.hash === '#top' && location.href`, 'the fragment link to reach SSS');
  say(`${here.path}${here.search} kept its parameters; saves in ${root}; ${frag} reached from a fragment`);
}

async function sss(page) {
  await until('120 frames', () => page.eval(`qbrtPage.frames() >= 120 || qbrtPage.phase !== 'running'`), 60000);
  if (touch) {
    await sssTouch(page);
  } else {
    // keys on the title screen and its menu
    for (const [code, key] of [['Enter', 'Enter'], ['ArrowDown', 'ArrowDown'], ['ArrowUp', 'ArrowUp'], ['Space', ' '], ['Escape', 'Escape']]) {
      await page.key('keyDown', code, key);
      await sleep(80);
      await page.key('keyUp', code, key);
      await sleep(300);
    }
  }
  const f0 = await page.eval('qbrtPage.frames()');
  await sleep(3000);
  const rate = ((await page.eval('qbrtPage.frames()')) - f0) / 3;
  await until('600 frames', () => page.eval(`qbrtPage.frames() >= 600 || qbrtPage.phase !== 'running'`), 120000);
  const p = await page.eval(`({ phase: qbrtPage.phase, frames: qbrtPage.frames(), exit: qbrtPage.exitCode,
    errors: qbrtPage.errors, audio: Module.qbrtState().audio ? Module.qbrtState().audio.state : 'none',
    rate: Module.qbrtState().audio ? Module.qbrtState().audio.sampleRate : 0,
    ahead: Module.qbrtState().audio ? Module.qbrtState().audioEnd - Module.qbrtState().audio.currentTime : 0 })`);
  if (p.phase !== 'running')
    fail(`the program is ${p.phase} (status ${p.exit}) after ${p.frames} frames: ${p.errors}`);
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  if (p.audio !== 'running' || !(p.ahead > 0))
    fail(`audio: the context is ${p.audio}, ${p.ahead} s scheduled`);
  // SSS makes its settings directory under $HOME, which the page keeps
  const kept = await page.eval(`({ state: Module.qbrtState().storage.state,
    dir: Module.qbrtFS.analyzePath('/home/web_user/.config/sss').exists })`);
  if (kept.state !== 'persistent' || !kept.dir)
    fail(`settings: storage ${kept.state}, /home/web_user/.config/sss ${kept.dir ? 'made' : 'missing'}`);
  // and starts in /, which is not kept, for its telemetry CSV (docs/adr/1067-*.md)
  const start = await page.eval('qbrtConfig.startDir');
  if (start !== '/')
    fail(`the page starts in ${start}, not in /`);
  // the canvas shows something: more than a few colours
  const colours = await page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; const s = new Set();
    for (let i = 0; i < d.length; i += 4 * 7) s.add(d[i] << 16 | d[i + 1] << 8 | d[i + 2]); return s.size; })()`);
  if (colours < 4)
    fail(`the canvas has ${colours} colours`);
  say(`${p.frames} frames, ${rate.toFixed(1)} per second; audio ${p.audio} at ${p.rate} Hz, ` +
      `${(p.ahead * 1000).toFixed(0)} ms scheduled; ${colours} colours sampled`);
}

// deepcable: the gallery app (apps/deepcable) from its own page, as a person starts it: Enter on the
// title and on the chamber's splash, turns, pause and resume. It must keep running with nothing
// on stderr, and the canvas must show its screen (more than a few colours: the cave palette).
async function deepcable(page) {
  const press = async (code, key, wait = 250) => {
    await page.key('keyDown', code, key);
    await sleep(80);
    await page.key('keyUp', code, key);
    await sleep(wait);
  };
  await sleep(1500);
  const colours = () => page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; const s = new Set();
    for (let i = 0; i < d.length; i += 4 * 5) s.add(d[i] << 16 | d[i + 1] << 8 | d[i + 2]); return s.size; })()`);
  const title = await colours();
  for (const [code, key] of [['Enter', 'Enter'], ['Enter', 'Enter'], ['ArrowDown', 'ArrowDown'], ['ArrowRight', 'ArrowRight'],
    ['KeyP', 'p'], ['KeyP', 'p'], ['ArrowUp', 'ArrowUp']])
    await press(code, key);
  await sleep(1500);
  const p = await page.eval(`({ phase: qbrtPage.phase, exit: qbrtPage.exitCode, errors: qbrtPage.errors })`);
  if (p.phase !== 'running')
    fail(`the program is ${p.phase} (status ${p.exit}): ${p.errors}`);
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  const dive = await colours();
  if (title < 6 || dive < 6)
    fail(`the canvas has ${title} colours on the title and ${dive} in the chamber`);
  say(`running after the title, the splash and a dive; ${title} colours on the title, ${dive} in the chamber`);
}

// The pinned third-party games of the gallery (qtrek, mars-rescue: unmodified sources of
// oracle-programs.ref, docs/adr/1654-*.md), from their own pages, as a person plays them. Each step
// presses a key and then requires the canvas to hold at least `min` pixels of each colour of `has`
// and fewer than `max` of each colour of `lacks` (counts over the whole canvas, which is the program's
// screen at its own resolution). The colours are those the games draw: qtrek's palette on SCREEN 13,
// Mars-Rescue's EGA colours on SCREEN 7. The program must be running after every step but a final
// one that makes it end, and stderr must stay empty.
const PINNED = {
  qtrek: {
    steps: [
      { what: 'the title screen', has: { ffff00: 200, aaaaaa: 500 }, lacks: { ff4100: 20 } },
      // The status bar: its frame (#0000ff, #000071) and labels (#ffbe00) are drawn the same on every
      // run. The two shield bars (#ff4100) are not: qtrek seeds its random numbers from the clock, so
      // hits taken and given change them (235 to 272 pixels in 50 runs here; CI saw 80 once), and
      // only that some are drawn is required (#662)
      { what: 'Space: the first level, with its status bar', key: ['Space', ' '], has: { ff4100: 10, '0000ff': 100, '000071': 100, ffbe00: 150 }, lacks: { aaaaaa: 100 } },
      { what: 'a turn and the phaser', key: ['ArrowUp', 'ArrowUp'], then: ['KeyH', 'h'], has: { ff4100: 10, '0000ff': 100, '000071': 100, ffbe00: 150 }, lacks: { aaaaaa: 100 } },
      { what: 'Esc: back to the title screen', key: ['Escape', 'Escape'], has: { ffff00: 200, aaaaaa: 500 }, lacks: { ff4100: 20 } },
      { what: 'Esc: leaves the game (SYSTEM)', key: ['Escape', 'Escape'], ends: 0 },
    ],
    then: qtrekHighScore,
  },
  'mars-rescue': {
    settle: 400,
    steps: [
      { what: 'the intro text', has: { ff5555: 500, '55ff55': 200, ffff55: 1000 } },
      { what: 'a key: the difficulty choice', key: ['Enter', 'Enter'], has: { ffff55: 500 }, lacks: { '55ff55': 20, ff5555: 20 } },
      { what: '2: wave 1 over the surface of Mars', key: ['Digit2', '2'], has: { aa0000: 5000 } },
      { what: 'thrusters', key: ['ArrowUp', 'ArrowUp'], then: ['ArrowRight', 'ArrowRight'], has: { aa0000: 2000 } },
      { what: 'Esc: the score screen of a failed mission', key: ['Escape', 'Escape'], has: { aaaaaa: 1000 }, lacks: { aa0000: 1000 } },
      { what: 'a key: the intro again', key: ['Space', ' '], has: { ff5555: 500, '55ff55': 200 } },
      // END (ADR-1628): exitGame ends with END, which waits for a key, so the program keeps running
      // until one comes. The thanks screen is a text page (ADR-1655): 80 by 25 cells of 8 by 16
      // pixels, "THANKS FOR PLAYING!" in light red, the credits in white and light green, and END's
      // prompt on the last row
      { what: 'Esc: exitGame, whose END waits for a key', key: ['Escape', 'Escape'], stays: true, size: [640, 400],
        has: { ff5555: 100, ffffff: 100, '55ff55': 150, '55ffff': 20 }, lacks: { aa0000: 1 } },
      { what: 'a key ends END and the program', key: ['Space', ' '], ends: 0 },
    ],
  },
};

async function pinned(page, name) {
  const press = async (code, key, wait) => {
    await page.key('keyDown', code, key);
    await sleep(80);
    await page.key('keyUp', code, key);
    await sleep(wait);
  };
  const look = (st) => {
    const hexes = [...Object.keys(st.has || {}), ...Object.keys(st.lacks || {})];
    return page.eval(`(() => { const c = document.getElementById('canvas');
      const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; const hexes = ${JSON.stringify(hexes)};
      const want = hexes.map((h) => parseInt(h, 16)); const n = hexes.map(() => 0);
      for (let i = 0; i < d.length; i += 4) { const k = want.indexOf(d[i] << 16 | d[i + 1] << 8 | d[i + 2]); if (k >= 0) n[k]++; }
      return { w: c.width, h: c.height, n: Object.fromEntries(hexes.map((h, k) => [h, n[k]])) }; })()`);
  };
  const wrong = (st, seen) => {
    const bad = [];
    if (st.size && (seen.w !== st.size[0] || seen.h !== st.size[1]))
      bad.push(`the canvas is ${seen.w} by ${seen.h}, ${st.size[0]} by ${st.size[1]} expected`);
    for (const [hex, min] of Object.entries(st.has || {}))
      if (seen.n[hex] < min)
        bad.push(`${seen.n[hex]} pixels of #${hex}, at least ${min} expected`);
    for (const [hex, max] of Object.entries(st.lacks || {}))
      if (seen.n[hex] >= max)
        bad.push(`${seen.n[hex]} pixels of #${hex}, fewer than ${max} expected`);
    return bad;
  };
  const counts = [];
  let good = 0;
  // A step's key is sent when the screen of the step before has its colours, after the game's
  // `settle` time if it has one. Keys that arrive before the program reads them wait in the page's
  // queue (docs/adr/1670-*.md), so no pause is needed for that; what a game does with them is its
  // own: Mars-Rescue's waitForKey flushes INKEY$ for 0.3 s before it waits for a key, so a key
  // within that time of a screen is read and dropped, as it is in qb64pe (without the 0.4 s its
  // first key was lost in 3 of 3 runs). The press is held for 80 ms, as a finger holds a key.
  for (const st of PINNED[name].steps) {
    const before = fails;
    if (st.key) {
      await sleep(PINNED[name].settle || 0);
      await press(...st.key, 0);
      if (st.then)
        await press(...st.then, 0);
    }
    // the screen reaches the step's colours and the program its phase: waited for, not slept
    // for, so what is measured does not depend on how many frames the browser ran by now
    if (st.ends !== undefined)
      await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), 20000).catch(() => {});
    const p = await page.eval(`({ phase: qbrtPage.phase, exit: qbrtPage.exitCode, errors: qbrtPage.errors })`);
    if (st.ends !== undefined) {
      if (p.phase !== 'ended' || p.exit !== st.ends)
        fail(`${st.what}: the program is ${p.phase} (status ${p.exit}), not ended with status ${st.ends}`);
    } else if (p.phase !== 'running') {
      fail(`${st.what}: the program is ${p.phase} (status ${p.exit}): ${p.errors}`);
      break;
    }
    if (p.errors)
      fail(`${st.what}: stderr: ` + p.errors.trim().split('\n').slice(0, 5).join(' | '));
    if (st.stays) {
      await sleep(1500);
      if ((await page.eval('qbrtPage.phase')) !== 'running')
        fail(`${st.what}: the program did not wait`);
    }
    let seen = await look(st);
    try {
      await until('the screen of the step', async () => !wrong(st, (seen = await look(st))).length, 20000);
    } catch (e) {
      for (const m of wrong(st, seen))
        fail(`${st.what}: ${m}`);
    }
    if (fails === before)
      good++;
    counts.push(`${st.what}${Object.keys(seen.n).length ? ' [' + Object.entries(seen.n).map(([h, n]) => `#${h} ${n}`).join(', ') + ']' : ''}`);
  }
  say(`${good} of ${PINNED[name].steps.length} steps as expected (${counts.join('; ')})`);
  if (PINNED[name].then)
    await PINNED[name].then(page);
}

// qtrek's high score (#727): the game keeps it in QTREK.HI, which it makes with a bare name at its
// start (loadHiScore) and writes when a game ends above it (saveHiScore). Winning one here would take
// a game of chance, so the page writes the file as saveHiScore does; after a reload the title screen
// must show that score: row 19, centred, colour #ffbe00, read as the character cells with that colour.
async function qtrekHighScore(page) {
  const file = '/app/QTREK.HI';
  if (!(await page.eval(`Module.qbrtFS.analyzePath('${file}').exists`)))
    return fail(`the game has made no ${file}`);
  await page.eval(`Module.qbrtFS.writeFile('${file}', ' 4321 \\r\\n')`);
  await until('the files to be written back', () => page.eval('Module.qbrtStorageIdle()'), 30000);
  await page.send('Page.reload');
  await settled(page, `window.qbrtPage && qbrtPage.phase === 'ready'`, 'the page to be loaded again');
  await begin(page);
  const row = () => page.eval(`(() => { const c = document.getElementById('canvas');
    if (c.width !== 320) return ''; const d = c.getContext('2d').getImageData(0, 18 * 8, 320, 8).data; let s = '';
    for (let x = 0; x < 40; x++) { let on = false; for (let i = 0; i < 64; i++) { const k = 4 * ((i >> 3) * 320 + x * 8 + (i & 7));
      on = on || (d[k] << 16 | d[k + 1] << 8 | d[k + 2]) === 0xffbe00; } s += on ? '#' : ' '; } return s; })()`);
  const want = ' '.repeat(12) + 'High score: 4321'.replace(/\S/g, '#') + ' '.repeat(12);
  let seen = '';
  try {
    await until('the high score', async () => (seen = await row()) === want, 20000);
    say('the high score is on the title screen after a reload');
  } catch (e) {
    fail(`the title screen shows no high score of four digits after a reload: '${seen}'`);
  }
}

// artillery: the gallery app (apps/artillery, Hoverlob) from its own page: Space on the title, then
// the barrel and power keys and Space to fire a shot. It must keep running with nothing on stderr, and
// the canvas must show the dusk sky and hills (more than a few colours) both on the title and after the shot.
async function artillery(page) {
  const press = async (code, key, wait = 200) => {
    await page.key('keyDown', code, key);
    await sleep(80);
    await page.key('keyUp', code, key);
    await sleep(wait);
  };
  await until('120 frames', () => page.eval(`qbrtPage.frames() >= 120 || qbrtPage.phase !== 'running'`), 60000);
  const colours = () => page.eval(`(() => { const c = document.getElementById('canvas');
    const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; const s = new Set();
    for (let i = 0; i < d.length; i += 4 * 5) s.add(d[i] << 16 | d[i + 1] << 8 | d[i + 2]); return s.size; })()`);
  const title = await colours();
  for (const [code, key] of [['Space', ' '], ['ArrowLeft', 'ArrowLeft'], ['ArrowUp', 'ArrowUp'], ['PageUp', 'PageUp'], ['Space', ' ']])
    await press(code, key);
  const f0 = await page.eval('qbrtPage.frames()');
  await until('60 frames of the shot', () => page.eval(`qbrtPage.frames() >= ${f0 + 60} || qbrtPage.phase !== 'running'`), 60000);
  const p = await page.eval(`({ phase: qbrtPage.phase, exit: qbrtPage.exitCode, errors: qbrtPage.errors })`);
  if (p.phase !== 'running')
    fail(`the program is ${p.phase} (status ${p.exit}): ${p.errors}`);
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  const shot = await colours();
  if (title < 8 || shot < 8)
    fail(`the canvas has ${title} colours on the title and ${shot} after a shot`);
  say(`running after the title and a shot; ${title} colours on the title, ${shot} after the shot`);
}

// SSS built with an unreachable telemetry server (scripts/web-test.sh), started
// with no arguments: the data notice and the callsign prompt are answered,
// the game goes on to its title screen, where it asks for the leaderboard,
// and the request fails in the browser (fetch rejects). The game must still
// run: no error on stderr, no exit, frames keep coming (docs/adr/1067-*.md).
async function sssNet(page) {
  const press = async (code, key, wait = 300) => {
    await page.key('keyDown', code, key);
    await sleep(80);
    await page.key('keyUp', code, key);
    await sleep(wait);
  };
  await until('120 frames', () => page.eval(`qbrtPage.frames() >= 120 || qbrtPage.phase !== 'running'`), 60000);
  await press('Space', ' ');
  for (const c of 'ABC')
    await press('Key' + c, c.toLowerCase());
  await press('Enter', 'Enter');
  // through the lead-in cards and the crawl to the title screen
  const seen = () => page.eval('qbFetches.filter((e) => e.state !== "pending").length');
  const t0 = Date.now();
  while (!(await seen()) && Date.now() - t0 < 120000) {
    await press('Space', ' ', 700);
    await press('Escape', 'Escape', 700);
    if (await page.eval(`qbrtPage.phase !== 'running'`))
      break;
  }
  const reqs = await page.eval('qbFetches');
  if (!reqs.length)
    fail('the game made no request');
  else if (reqs.some((e) => e.state === 'ok'))
    fail('a request got through: ' + JSON.stringify(reqs));
  else
    say(`${reqs.length} request(s), ${reqs.map((e) => `${e.method} ${e.state}`).join(', ')}`);
  // a small POST is first sent with keepalive (docs/adr/1067-*.md); the
  // keepalive check below covers it whether or not the game makes one
  const smallPost = reqs.find((e) => e.method === 'POST' && e.bytes > 0 && e.bytes <= 65536);
  if (smallPost && !smallPost.keepalive)
    fail('a small POST had no keepalive: ' + JSON.stringify(smallPost));
  const f0 = await page.eval('qbrtPage.frames()');
  await until('120 more frames', () => page.eval(`qbrtPage.frames() >= ${f0 + 120} || qbrtPage.phase !== 'running'`), 60000);
  const p = await page.eval(`({ phase: qbrtPage.phase, frames: qbrtPage.frames(), exit: qbrtPage.exitCode, errors: qbrtPage.errors })`);
  if (p.phase !== 'running')
    fail(`the program is ${p.phase} (status ${p.exit}) after ${p.frames} frames: ${p.errors}`);
  if (p.errors)
    fail('stderr: ' + p.errors.trim().split('\n').slice(0, 5).join(' | '));
  say(`still running at frame ${p.frames} after the failed request`);
}

// Synthetic gamepads, the page's side: fp.pads is what navigator.getGamepads
// returns (4 slots, null where there is none).
const FAKE_PADS = `(() => {
  const fp = window.fp = { pads: [null, null, null, null], hidden: false };
  // hidden as browser.js sees it ($qbrtWebHidden): a visibilitychange, or a
  // pagehide and a pageshow
  fp.hide = (hidden) => { fp.hidden = hidden; document.dispatchEvent(new Event('visibilitychange')); };
  fp.leave = (gone) => window.dispatchEvent(new PageTransitionEvent(gone ? 'pagehide' : 'pageshow', { persisted: true }));
  fp.make = (slot, id, mapping, nb, na) => {
    fp.pads[slot] = { index: slot, id, connected: true, mapping, timestamp: 0,
      buttons: Array.from({ length: nb }, () => ({ pressed: false, touched: false, value: 0 })),
      axes: new Array(na).fill(0) };
  };
  fp.button = (slot, i, v) => { const b = fp.pads[slot].buttons[i]; b.value = v; b.pressed = v > 0.5; };
  fp.axis = (slot, i, v) => { fp.pads[slot].axes[i] = v; };
  fp.drop = (slot) => { fp.pads[slot] = null; };
  navigator.getGamepads = () => fp.pads;
  Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => (fp.hidden ? 'hidden' : 'visible') });
})()`;

// The controllers as pads.bas prints them (see it for the line formats),
// against synthetic gamepads. Every step does something to a pad and names
// the lines the program must print for it, no more and no fewer.
async function pads(page) {
  let consumed = 0, steps = 0;
  const step = async (label, act, want, unordered = false) => {
    const start = consumed;
    await act;
    const tail = async () => {
      const t = await page.eval('qbrtPage.output');
      return [t, t.slice(start).split('\n').filter(Boolean)];
    };
    const t0 = Date.now();
    while (Date.now() - t0 < 4000 && (await tail())[1].length < want.length)
      await sleep(30);
    await sleep(want.length ? 250 : 500);
    const [t, got] = await tail();
    consumed = t.length;
    steps++;
    const a = unordered ? [...got].sort() : got, b = unordered ? [...want].sort() : want;
    if (a.length !== b.length || a.some((l, i) => l !== b[i]))
      fail(`${label}: the program printed\n    ${got.join('\n    ') || '(nothing)'}\n  wanted\n    ${want.join('\n    ') || '(nothing)'}`);
  };
  const ev = (js) => page.eval(js);
  const axes = (o) => Object.keys(o).map(Number).sort((x, y) => x - y).filter((k) => o[k] !== 0).map((k) => `${k}:${o[k]},`).join('');
  const REST = { 3: -1000, 6: -1000 };
  const line = (dev, b, a) => `pad ${dev} B=${b} A=${axes(a)}`;
  const rest = (dev, b = '', extra = {}) => line(dev, b, { ...REST, ...extra });
  const name = (dev, id, counts, gone = '') => `dev ${dev} [CONTROLLER][[NAME][${id}]][BUTTON][AXIS]${gone} ${counts}`;
  const ID = 'Test Pad (STANDARD GAMEPAD Vendor: 1234 Product: abcd)';
  const ID2 = 'Test Pad Two (STANDARD GAMEPAD Vendor: 1234 Product: abcd)';
  const ID3 = 'Test Pad Three (STANDARD GAMEPAD Vendor: 1234 Product: abcd)';
  const std = (slot, id, js = '') => ev(`fp.make(${slot}, ${JSON.stringify(id)}, 'standard', 17, 4); ${js}`);
  const press = (slot, i, v = 1) => ev(`fp.button(${slot}, ${i}, ${v})`);
  const stick = (slot, i, v) => ev(`fp.axis(${slot}, ${i}, ${v})`);

  if (touch)
    return padTouch(page, step, { ev, std, press, stick, ID, line, rest });

  // a browser that refuses the page its gamepads: the program goes on without one
  await step('gamepads that are not allowed', ev('fp.allowed = navigator.getGamepads; navigator.getGamepads = () => { throw new DOMException("not allowed", "SecurityError"); }; 1'), []);
  const phase = await ev('navigator.getGamepads = fp.allowed; qbrtPage.phase');
  if (phase !== 'running')
    fail('gamepads that are not allowed: the program is ' + phase);

  // a standard pad at rest: every resting value is reported (the triggers at
  // -1, the sticks within a hair of 0), and the first line is the first event
  await step('a standard pad at rest', std(0, ID),
    [name(3, ID, '11 8'), 'pad 3 B= A=', rest(3).replace('6:-1000,', ''), rest(3)]);

  // every button: the standard index -> the native one, from 1
  for (const [s, n] of [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [8, 7], [9, 8], [16, 9], [10, 10], [11, 11]]) {
    await step(`standard button ${s} down`, press(0, s), [rest(3, `${n},`)]);
    await step(`standard button ${s} up`, press(0, s, 0), [rest(3)]);
  }
  // the triggers are axes 3 and 6, from -1 (resting) to 1, 0 to 255 scaled
  for (const [s, n] of [[6, 3], [7, 6]]) {
    const other = n === 3 ? 6 : 3;
    await step(`trigger ${s} full`, press(0, s, 1), [line(3, '', { [other]: -1000, [n]: 1000 })]);
    await step(`trigger ${s} a fifth`, press(0, s, 0.2), [line(3, '', { [other]: -1000, [n]: -600 })]);
    await step(`trigger ${s} released`, press(0, s, 0), [rest(3)]);
  }
  // the sticks: axes 1 and 2 (left), 4 and 5 (right)
  for (const [s, n] of [[0, 1], [1, 2], [2, 4], [3, 5]]) {
    await step(`stick axis ${s} to 1`, stick(0, s, 1), [rest(3, '', { [n]: 1000 })]);
    await step(`stick axis ${s} to -1`, stick(0, s, -1), [rest(3, '', { [n]: -1000 })]);
    await step(`stick axis ${s} to a half`, stick(0, s, 0.5), [rest(3, '', { [n]: 500 })]);
    await step(`stick axis ${s} to -half`, stick(0, s, -0.5), [rest(3, '', { [n]: -500 })]);
    await step(`stick axis ${s} centred`, stick(0, s, 0), [rest(3)]);
  }
  // the d-pad is the hat: axis 7 (left -1, right 1) and 8 (up -1, down 1)
  for (const [lo, hi, n] of [[14, 15, 7], [12, 13, 8]]) {
    await step(`d-pad ${lo} down`, press(0, lo), [rest(3, '', { [n]: -1000 })]);
    await step(`d-pad ${hi} down too`, press(0, hi), [rest(3)]);
    await step(`d-pad ${lo} up`, press(0, lo, 0), [rest(3, '', { [n]: 1000 })]);
    await step(`d-pad ${hi} up`, press(0, hi, 0), [rest(3)]);
    await step(`d-pad ${hi} down`, press(0, hi), [rest(3, '', { [n]: 1000 })]);
    await step(`d-pad ${hi} up again`, press(0, hi, 0), [rest(3)]);
  }
  // the d-pad is not buttons 13 to 16
  await step('no button for the d-pad', press(0, 12), [rest(3, '', { 8: -1000 })]);
  await step('the d-pad released', press(0, 12, 0), [rest(3)]);

  // disconnect: the values go back to 0, then the device is disconnected
  await step('disconnect', ev('fp.drop(0)'),
    [name(3, ID, '11 8', '[DISCONNECTED]'), rest(3).replace('3:-1000,', ''), 'pad 3 B= A=']);
  // the same pad again with A, the left trigger and the left stick held at
  // first sight: it takes its slot back and reports what is held
  await step('reconnect with input held',
    std(0, ID, 'fp.button(0, 0, 1); fp.button(0, 6, 1); fp.axis(0, 0, 0.5)'),
    [name(3, ID, '11 8'), 'pad 3 B=1, A=', 'pad 3 B=1, A=1:500,', 'pad 3 B=1, A=1:500,3:1000,',
     'pad 3 B=1, A=1:500,3:1000,6:-1000,']);
  // what was held is released, and the state is the resting one
  await step('release all', ev('fp.button(0, 0, 0); fp.button(0, 6, 0); fp.axis(0, 0, 0)'),
    [line(3, '', { 1: 500, 3: 1000, 6: -1000 }), line(3, '', { 3: 1000, 6: -1000 }), rest(3)]);

  // another pad at the same index (another id, the same vendor and product,
  // so it takes the same device) while A is held: released, then what the new
  // pad holds
  await step('A held', press(0, 0), [rest(3, '1,')]);
  await step('another pad, A held',
    std(0, ID2, 'fp.button(0, 0, 1)'),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=', 'pad 3 B=1, A=', line(3, '1,', { 3: -1000 }), rest(3, '1,')]);
  await step('another pad again, nothing held', std(0, ID3),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=', line(3, '', { 3: -1000 }), rest(3)]);

  // the page loses focus: everything is released, and nothing is read until it
  // is back, when what is held is reported again
  await step('A held before blur', press(0, 0), [rest(3, '1,')]);
  await step('blur', ev(`window.dispatchEvent(new Event('blur'))`),
    [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=']);
  await step('B pressed while blurred', press(0, 1), []);
  await step('focus', ev(`window.dispatchEvent(new Event('focus'))`),
    ['pad 3 B=1, A=', 'pad 3 B=1,2, A=', line(3, '1,2,', { 3: -1000 }), rest(3, '1,2,')]);
  await step('A and B released', ev('fp.button(0, 0, 0); fp.button(0, 1, 0)'), [rest(3, '2,'), rest(3)]);
  // hidden, as a background tab is, or left, as a page kept for the back button is
  for (const [how, away, back] of [['hidden', 'fp.hide(true)', 'fp.hide(false)'], ['left', 'fp.leave(true)', 'fp.leave(false)']]) {
    await step(`A held before the page is ${how}`, press(0, 0), [rest(3, '1,')]);
    await step(`the page ${how}`, ev(away), [rest(3), line(3, '', { 6: -1000 }), 'pad 3 B= A=']);
    await step(`B pressed while ${how}`, press(0, 1), []);
    await step(`the page back, was ${how}`, ev(back),
      ['pad 3 B=1, A=', 'pad 3 B=1,2, A=', line(3, '1,2,', { 3: -1000 }), rest(3, '1,2,')]);
    await step('A and B released', ev('fp.button(0, 0, 0); fp.button(0, 1, 0)'), [rest(3, '2,'), rest(3)]);
  }
  // hidden without the focus: back only when both are
  await step('blur, then hidden', ev(`window.dispatchEvent(new Event('blur')); fp.hide(true)`),
    [line(3, '', { 6: -1000 }), 'pad 3 B= A=']);
  await step('shown, still without the focus', ev('fp.hide(false)'), []);
  await step('and the focus', ev(`window.dispatchEvent(new Event('focus'))`), [line(3, '', { 3: -1000 }), rest(3)]);

  // any other mapping: the browser's own order and values, unchanged
  const PID = 'Plain Pad (Vendor: 0abc Product: 0def)';
  await step('a pad with no mapping', ev(`fp.make(1, ${JSON.stringify(PID)}, '', 6, 3)`),
    [`dev 4 [CONTROLLER][[NAME][${PID}]][BUTTON][AXIS] 6 3`]);
  await step('its button 5', press(1, 4), ['pad 4 B=5, A=']);
  await step('its axis 2', stick(1, 1, 0.5), ['pad 4 B=5, A=2:500,']);
  await step('its axis 3', stick(1, 2, -1), ['pad 4 B=5, A=2:500,3:-1000,']);
  await step('its button 5 and axes released', ev('fp.button(1, 4, 0); fp.axis(1, 1, 0); fp.axis(1, 2, 0)'),
    ['pad 4 B= A=2:500,3:-1000,', 'pad 4 B= A=3:-1000,', 'pad 4 B= A=']);
  // held at first sight, a button's analog value is not its press
  await step('a pad with no mapping, held at first sight',
    ev(`fp.make(2, 'Other Pad (Vendor: 0123 Product: 0456)', '', 3, 3); fp.button(2, 0, 1); fp.pads[2].buttons[1].value = 0.9; fp.axis(2, 2, -0.75)`),
    ['dev 5 [CONTROLLER][[NAME][Other Pad (Vendor: 0123 Product: 0456)]][BUTTON][AXIS] 3 3', 'pad 5 B=1, A=', 'pad 5 B=1, A=3:-750,']);
  await step('its pad unplugged', ev('fp.drop(2)'),
    ['dev 5 [CONTROLLER][[NAME][Other Pad (Vendor: 0123 Product: 0456)]][BUTTON][AXIS][DISCONNECTED] 3 3', 'pad 5 B= A=3:-750,', 'pad 5 B= A=']);
  // the same vendor, product and counts, the id in the form Firefox gives it: the slot is taken back
  await step('its pad back with a Firefox id', ev(`fp.make(2, '0123-0456-Other Pad', '', 3, 3)`),
    ['dev 5 [CONTROLLER][[NAME][Other Pad (Vendor: 0123 Product: 0456)]][BUTTON][AXIS] 3 3']);

  // a standard pad with fewer controls than the layout: 11 buttons and 8 axes all the same, the missing at rest
  const SID = 'Small Pad (STANDARD GAMEPAD Vendor: 0001 Product: 0002)';
  await step('a standard pad with 10 buttons and 2 axes', ev(`fp.make(3, ${JSON.stringify(SID)}, 'standard', 10, 2)`),
    [name(6, SID, '11 8'), 'pad 6 B= A=', line(6, '', { 3: -1000 }), rest(6)]);
  await step('its Start', press(3, 9), [rest(6, '8,')]);
  await step('its Start released', press(3, 9, 0), [rest(6)]);
  // and one with more: a button beyond the layout is dropped
  await step('a standard button 17', ev(`fp.make(3, ${JSON.stringify(SID)}, 'standard', 18, 4); fp.button(3, 17, 1)`), []);
  // the same id with another mapping is another pad
  await step('its mapping gone', ev(`fp.make(3, ${JSON.stringify(SID)}, '', 2, 1)`),
    [name(6, SID, '11 8', '[DISCONNECTED]'), name(7, SID, '2 1'), line(6, '', { 6: -1000 }), 'pad 6 B= A=']);
  say(`${steps} steps matched`);
}

// The touch controls' pad (the first device) beside a standard gamepad (the
// second): each control is the same button or axis number on both.
async function padTouch(page, step, { ev, std, press, stick, ID, line, rest }) {
  const { at, stickR: R } = await controls(page);
  const TOUCH = 'Microsoft X-Box 360 pad';
  await step('the touch pad and a standard pad', std(0, ID),
    [`dev 3 [CONTROLLER][[NAME][${TOUCH}]][BUTTON][AXIS] 11 8`, `dev 4 [CONTROLLER][[NAME][${ID}]][BUTTON][AXIS] 11 8`,
     'pad 4 B= A=', rest(4).replace('6:-1000,', ''), rest(4)]);
  for (const [k, s, n] of [['a', 0, 1], ['b', 1, 2], ['x', 2, 3], ['y', 3, 4], ['back', 8, 7], ['start', 9, 8]]) {
    await step(`touch ${k}`, page.finger('start', 1, ...at[k]), [`pad 3 B=${n}, A=`]);
    await step(`touch ${k} lifted`, page.finger('end', 1), ['pad 3 B= A=']);
    await step(`standard button ${s}`, press(0, s), [rest(4, `${n},`)]);
    await step(`standard button ${s} up`, press(0, s, 0), [rest(4)]);
  }
  // the stick: full to the right is axis 1, full up axis 2 (-1)
  const [sx, sy] = at.stick;
  await step('touch stick centre', page.finger('start', 2, sx, sy), []);
  await step('touch stick right', page.finger('move', 2, sx + R, sy), ['pad 3 B= A=1:1000,']);
  await step('touch stick up', page.finger('move', 2, sx, sy - 2 * R), ['pad 3 B= A=', 'pad 3 B= A=2:-1000,']);
  await step('touch stick released', page.finger('end', 2), ['pad 3 B= A=']);
  await step('standard stick right', stick(0, 0, 1), [rest(4, '', { 1: 1000 })]);
  await step('standard stick up', ev('fp.axis(0, 0, 0); fp.axis(0, 1, -1)'), [rest(4), rest(4, '', { 2: -1000 })]);
  await step('standard stick released', stick(0, 1, 0), [rest(4)]);
  // blur releases a touch held down, and the gamepad's triggers
  await step('touch A held', page.finger('start', 3, ...at.a), ['pad 3 B=1, A=']);
  await step('blur', ev(`window.dispatchEvent(new Event('blur'))`),
    ['pad 3 B= A=', line(4, '', { 6: -1000 }), 'pad 4 B= A='], true);
  await step('the finger lifted after the blur', page.finger('end', 3), []);
  await step('focus', ev(`window.dispatchEvent(new Event('focus'))`), [line(4, '', { 3: -1000 }), rest(4)]);
  // so does hiding, the stick too
  await step('touch A held again', page.finger('start', 4, ...at.a), ['pad 3 B=1, A=']);
  await step('touch stick held', page.finger('start', 5, sx, sy), []);
  await step('touch stick held right', page.finger('move', 5, sx + R, sy), ['pad 3 B=1, A=1:1000,']);
  await step('hidden', ev('fp.hide(true)'),
    ['pad 3 B= A=1:1000,', 'pad 3 B= A=', line(4, '', { 6: -1000 }), 'pad 4 B= A='], true);
  await step('the fingers lifted while hidden', page.finger('end', 4).then(() => page.finger('end', 5)), []);
  await step('shown', ev('fp.hide(false)'), [line(4, '', { 3: -1000 }), rest(4)]);
  await step('touch A after it', page.finger('start', 6, ...at.a), ['pad 3 B=1, A=']);
  await step('touch A lifted', page.finger('end', 6), ['pad 3 B= A=']);
  say('touch and standard pads match');
}

await main();
