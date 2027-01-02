// What the browser build of the IDE shows beside the IDE itself (docs/adr/1711-*.md): a box in the corner
// with the progress of a build and Stop, or with a message; over the whole page the program that runs; and in a strip
// that the IDE leaves free the buttons Open from this device and Download (docs/adr/1916-*.md) and IDE source (1929).
//
//   const panel = new Panel(cancel);          // cancel(what): Stop, during a 'build', a 'load' or a 'check'
//   panel.building(); panel.progress(step, done, total); panel.idle();
//   panel.tell(text, until);                  // stays until Close, below what is there; there once; waits for the end
//                                             // of a build, a check, a load or a program that runs; until: 'build' when
//                                             // the next build makes it untrue, 'log' for the reason of a failed build
//   panel.log(text);                          // the compiler's log, in place of that reason, which it has too
//   const close = panel.offer(text, { Delete() {} }, closed);  // a box of its own with these buttons and Close,
//                                             // which stays until it is answered; closed() when it has gone
//   panel.unknown(command);                   // a SHELL command that nothing here serves
//   panel.failed(command, error);             // an exception while one was served
//   await panel.run(program, on);             // the program's exit status, 0 when it was stopped
//   await panel.runInside(program);           // the same for one of the IDE that runs there, over it (docs/adr/1930-*.md)
//   const done = panel.buildingInside(cancel); done(text);  // that IDE waits for a build, with Stop; text: why it failed, or ''
//   panel.say(text);                          // about that IDE, in the bar over it
//   panel.checking(run, name, line, second);   // where the IDE is in the program, which it reads twice; run: before a build
//   panel.checked();                          // it has read it, or stopped
//   panel.loading(text); panel.loaded();      // the source of the IDE is on its way
//   panel.withdraw(text);                     // a message that is no longer true
//   panel.device({ open(file) {}, download() {}, own() {} });  // what the three buttons do
//   panel.opens(); panel.program(name);       // the IDE can open a file; what Download gives, '' for nothing
//   await panel.opening(name); panel.opened(); // the IDE loads a file, in which the page can stand still: it is drawn before
//   panel.busy                                // a build runs, or the IDE reads the program and hears nothing
//
// The buttons for the display size (runtime/backends/browser/page.js, docs/adr/1959-*.md) are in the strip too, and while
// a program runs in the bar over it: what they say holds for every program.
//
// Shift+F6 goes to the buttons of the strip and Tab to the next ones, those of the boxes too; Escape goes back to the IDE.
//
// A program that showed a window goes away when it ends, as its window does on a desktop. The text of a
// console program, or of one that ended with a status, stays until a key or Close.
import { ProgramFrame, keepVisible } from '../run/frame.mjs';

const STYLE = `
#ide-side, #ide-program { font: 14px sans-serif; color: #ddd; }
#stage { right: 120px; }
#ide-files { position: fixed; top: 0; right: 0; width: 120px; box-sizing: border-box; padding: 4px; display: flex; flex-direction: column; gap: 6px; }
#ide-files button { font: 13px sans-serif; min-height: 32px; padding: 2px 8px; overflow: hidden; text-overflow: ellipsis; }
#ide-side { position: fixed; top: 0.5em; right: 128px; max-width: min(40em, calc(100vw - 136px)); }
@media (max-aspect-ratio: 8/5) {
  #stage { top: 40px; right: 0; }
  #ide-files { left: 0; width: auto; flex-direction: row; }
  #ide-files button { white-space: nowrap; }
  #ide-side { top: 44px; right: 0.5em; max-width: min(40em, calc(100vw - 1em)); }
}
#ide-box, #ide-offers > div { background: #333; border: 1px solid #888; padding: 0.5em; margin-bottom: 0.5em; }
#ide-offers pre { max-height: 20vh; }
#ide-offers .long pre { max-height: 60vh; font: inherit; }
#ide-program:not([hidden]) ~ #ide-side #ide-offers { display: none; }
#ide-program { position: fixed; inset: 0; display: grid; grid-template-rows: auto 1fr; background: #222; }
#ide-files > #size.qbrt-size > button:not([hidden]) { height: 32px; }
/* at the end for the eye; for Tab before Stop, which stays next to the program */
#ide-bar > .qbrt-size { order: 1; margin-left: auto; }
#ide-program > div { display: flex; gap: 0.7em; align-items: center; padding: 0.4em; }
#ide-screen iframe { position: absolute; width: 100%; height: 100%; border: 0; background: #000; }
#ide-side pre { margin: 0 0 0.5em; max-height: 50vh; overflow: auto; font: 13px monospace; white-space: pre-wrap; }
#ide-program > #ide-screen { display: block; position: relative; padding: 0; background: #000; }
#ide-box[hidden], #ide-program[hidden], #ide-box [hidden] { display: none; }
#ide-side button, #ide-program button { font: inherit; padding: 0.2em 1em; }`;
const HTML = `
<div id="ide-files"><button type="button" id="ide-open" title="Shift+F6 goes to the buttons, Escape back to the IDE" aria-keyshortcuts="Shift+F6" disabled>Open from this device</button><button type="button" id="ide-download" disabled>Download</button><button type="button" id="ide-own" title="The source of the IDE itself, to change and to run" disabled>IDE source</button><input id="ide-file" hidden></div>
<div id="ide-program" tabindex="-1" hidden><div id="ide-bar"><button type="button" id="ide-stop"></button><span id="ide-state" role="status"></span></div><div id="ide-screen"></div></div>
<div id="ide-side"><div role="status" aria-atomic="false"><div id="ide-box" hidden><pre id="ide-text"></pre><button type="button" id="ide-button"></button> <span id="ide-status"></span></div></div><div id="ide-offers" role="status"></div></div>`;

// as Chrome and Firefox say it
const MEMORY = /\bout of memory\b|could not allocate memory|allocation failed/i, NO_MEMORY = 'The browser has no memory left for this program. Close other pages and run it again';
const MB = (bytes) => (bytes / 1e6).toFixed(0);
const STEPS = {
  download: (done, total) => `Loading the compiler: ${MB(done)} of ${MB(total)} MB`,
  translate: () => 'Translating',
  compile: (done, total) => (total > 1 ? `Compiling: ${done} of ${total} parts` : 'Compiling'),
  link: () => 'Linking',
};
const at = (id) => document.getElementById(id);
const MOMENT = 800;
const SIZE = window.qbrtPage?.display;
const RUNNING = 'The IDE that you have built is running.', STOPS = 'Stop ends the IDE inside, with all that you typed in it.';

// A key that has closed the program may still be held: its repeats and its release are not for the IDE.
function letGo(code) {
  const hear = (e) => {
    if (e.code !== code)
      return;
    if (e.type === 'keyup' || !e.repeat)
      for (const type of ['keydown', 'keyup'])
        window.removeEventListener(type, hear, true);
    if (e.type === 'keyup' || e.repeat) {
      e.preventDefault();
      e.stopImmediatePropagation();
    }
  };
  for (const type of ['keydown', 'keyup'])
    window.addEventListener(type, hear, true);
}

export class Panel {
  #cancel;
  #build = false;
  #wait = '';         // what the box says is under way when there is no build: 'check' or 'load'
  #load = '';         // how far a load is that runs, also while a build or a check has the box
  #read = -Infinity;  // when the IDE last said where it is in the program, -Infinity when it is not at it
  #began = 0;         // and when it said so first
  #told = [];         // the messages that were not closed, { text, until }; the box has them when nothing is under way
                      // and no program is over the page
  #key = '';          // the code of the key that is held on the program's page
  // The program that is seen, while there is one: { frame, end, below, grows, bar, back, ended, cancel, pressed, since }. end gives its status to
  // run()'s caller; below is the IDE that has started it, when that runs in a frame too; grows, that it is an IDE; bar, what is over it: the button
  // and a text; cancel stops the build that it waits for; pressed, that there was a key or a click in it since the last
  // one on the page and the last build; since, when it was seen again after a build or a program of it
  #program = null;

  constructor(cancel) {
    this.#cancel = cancel;
    document.head.append(Object.assign(document.createElement('style'), { textContent: STYLE }));
    document.body.insertAdjacentHTML('beforeend', HTML);
    keepVisible(at('ide-program'));
    // the runtime takes every key of the page for the IDE
    for (const type of ['keydown', 'keyup'])
      at('ide-program').addEventListener(type, (e) => {
        e.stopPropagation();
        this.#key = type === 'keydown' ? e.code : '';
      });
    at('ide-program').addEventListener('keydown', (e) => {
      if (!this.#program?.ended) {
        // the browser's own F5, Ctrl+R and the like would lose the text in the IDE; these use the button
        if (![' ', 'Enter', 'Tab'].includes(e.key))
          e.preventDefault();
        return;
      }
      e.preventDefault();
      this.#close();
    });
    // the topmost thing only: a build, a program, and then the IDE in which it was started
    at('ide-stop').addEventListener('click', () => {
      const p = this.#program;
      if (p?.cancel)
        p.cancel();
      else if (p && performance.now() - p.since > MOMENT)
        this.#close();
      // the second press of a double click was for what has just gone, and has taken the focus to the button
      else if (p)
        (p.ended ? at('ide-program') : p.frame).focus();
    });
    // a press on the page is not one in the IDE inside, though the browser takes it for both
    for (const type of ['keydown', 'pointerdown'])
      window.addEventListener(type, () => this.pressed(), true);
    this.#keys();
    this.#sizes();
    // the focus, and with it a phone's keyboard, stays in the IDE, or goes back there from another button; a text can
    // still be marked
    for (const id of ['ide-files', 'ide-side'])
      at(id).addEventListener('mousedown', (e) => {
        if (!e.target.closest('button'))
          return;
        e.preventDefault();
        if (document.activeElement?.closest('#ide-files, #ide-side'))
          document.activeElement.blur();
      });
    at('ide-button').addEventListener('click', () => {
      at('ide-button').blur();
      if (this.#build || this.#wait)
        this.#cancel(this.#wait || 'build');
      else {
        this.#told = [];
        this.idle();
      }
    });
  }

  // To fill the window is of use for a program over the page, but not for the IDE inside, which takes the size of its
  // frame by itself (docs/adr/1701-*.md)
  #cover() {
    SIZE?.cover(this.#program && this.#program.grows);
  }

  // The buttons for the display size, which the page has made
  #sizes() {
    if (!SIZE)
      return;
    at('ide-files').append(SIZE.element);
    SIZE.onchange = () => {
      for (let p = this.#program; p; p = p.below)
        p.frame.filled = SIZE.filled();
    };
    // after a press the keys go to the program that is seen, or to the page's bar when it has ended or waits
    SIZE.back = () => {
      const p = this.#program;
      if (p)
        (p.ended || p.cancel ? at('ide-program') : p.frame).focus();
    };
  }

  // Of the buttons beside the IDE
  #keys() {
    document.addEventListener('keydown', (e) => {
      if (e.key !== 'F6' || !e.shiftKey || e.ctrlKey || e.altKey || this.#program)
        return;
      e.preventDefault();
      e.stopPropagation();
      document.querySelector('#ide-files button:enabled')?.focus();
    });
    for (const id of ['ide-files', 'ide-side'])
      for (const type of ['keydown', 'keyup'])
        at(id).addEventListener(type, (e) => {
          // pressed in the IDE, perhaps, which then has to know that it is up
          if (type === 'keyup' && ['Shift', 'Control', 'Alt', 'Meta'].includes(e.key))
            return;
          e.stopPropagation();
          if (![' ', 'Enter', 'Tab'].includes(e.key))
            e.preventDefault();
          // a button gives the focus back when it is pressed
          if (type === 'keydown' && ['Enter', 'Escape'].includes(e.key))
            letGo(e.code);
          if (type === 'keydown' && e.key === 'Escape')
            document.activeElement.blur();
        });
  }

  get busy() {
    return this.#build || performance.now() - this.#read < 1000;
  }

  device({ open, download, own }) {
    // A new field for each press: the same file again is then a change too, and a window that the browser still takes to
    // be open does not stop the next one
    const choose = () => {
      const field = Object.assign(document.createElement('input'), { type: 'file', id: 'ide-file', hidden: true });
      field.addEventListener('change', () => field.files.length && open(field.files[0]));
      at('ide-file').replaceWith(field);
      field.click();
    };
    for (const [id, action] of [['ide-open', choose], ['ide-download', download], ['ide-own', own]]) {
      at(id).addEventListener('click', () => {
        at(id).blur();
        action();
      });
    }
  }

  opens() {
    at('ide-open').disabled = at('ide-own').disabled = false;
  }

  program(name) {
    const label = ('Download ' + name).trim();
    at('ide-download').disabled = !name;
    if (at('ide-download').textContent !== label)
      at('ide-download').title = at('ide-download').textContent = label;
  }

  opening(name) {
    if (at('ide-box').hidden)
      this.#box('', 'Close', '');
    at('ide-status').textContent = 'Opening ' + name;
    // the second frame comes when the first has been drawn; a page that nobody sees has none
    return new Promise((drawn) => {
      requestAnimationFrame(() => requestAnimationFrame(drawn));
      setTimeout(drawn, 300);
    });
  }

  opened() {
    if (this.#build || this.#wait)
      return;
    at('ide-status').textContent = '';
    if (!this.#told.length)
      at('ide-box').hidden = true;
  }

  // Most programs are read in less than half a second, and nobody waits while no program is to be made
  checking(run, name, line, second) {
    const now = performance.now();
    if (this.#read === -Infinity)
      this.#began = now;
    this.#read = now;
    if (!run || now - this.#began < 500)
      return this.#over('check');
    if (this.#wait !== 'check') {
      this.#begin();
      this.#box('', 'Stop', '');
    }
    this.#wait = 'check';
    at('ide-status').textContent = `The IDE checks the program, ${second ? 'second' : 'first'} time of two: ${name}, line ${line.toLocaleString('en')}`;
  }

  checked() {
    this.#read = -Infinity;
    this.#over('check');
  }

  loading(text) {
    this.#load = text;
    if (this.#build || this.#wait === 'check')
      return;
    if (this.#wait !== 'load')
      this.#box('', 'Stop', '');
    this.#wait = 'load';
    at('ide-status').textContent = text;
  }

  loaded() {
    this.#load = '';
    this.#over('load');
  }

  withdraw(text) {
    this.#told = this.#told.filter((m) => m.text !== text);
    this.#messages();
  }

  #over(wait) {
    if (this.#wait === wait)
      this.idle();
  }

  // what the build before has told is no longer true; a check of the program that takes long is part of the next one
  #begin() {
    this.#told = this.#told.filter((m) => !m.until);
  }

  building() {
    this.#read = -Infinity;
    this.#build = true;
    this.#wait = '';
    this.#begin();
    this.#box('', 'Stop', 'Starting');
  }

  progress(step, done, total) {
    const text = STEPS[step](done, total);
    if (this.#program?.cancel)
      this.#bar(this.#program, 'Stop', `The IDE inside builds your program: ${text}. Stop ends only the build.`);
    else
      at('ide-status').textContent = text;
  }

  idle() {
    this.#build = false;
    this.#wait = '';
    // a load has its box and Stop again, and what there is to tell comes after it
    if (this.#load)
      return this.loading(this.#load);
    this.#messages();
  }

  #messages() {
    if (this.#build || this.#wait)
      return;
    if (this.#told.length && !this.#program)
      this.#box(this.#told.map((m) => m.text).join('\n'), 'Close', '');
    else
      at('ide-box').hidden = true;
  }

  // what waits has not been seen, and stays
  log(text) {
    if (!this.#build && !this.#wait && !this.#program)
      this.#told = this.#told.filter((m) => m.until !== 'log');
    this.tell(text, 'log');
  }

  tell(text, until = '') {
    if (!this.#told.some((m) => m.text === text))
      this.#told.push({ text, until });
    this.#messages();
  }

  offer(text, buttons, closed, long = false) {
    const box = Object.assign(document.createElement('div'), { className: long ? 'long' : '' });
    const close = () => {
      if (!box.isConnected)
        return;
      box.remove();
      closed();
    };
    box.append(Object.assign(document.createElement('pre'), { textContent: text }));
    for (const [name, action] of Object.entries({ ...buttons, Close: close })) {
      const button = Object.assign(document.createElement('button'), { type: 'button', textContent: name });
      button.addEventListener('click', () => {
        button.blur();
        action();
      });
      box.append(button, ' ');
    }
    at('ide-offers').append(box);
    return close;
  }

  unknown(command) {
    this.tell('The IDE asked for a command that this page does not have: ' + command);
  }

  failed(command, error) {
    this.tell(`This page failed at a command of the IDE: ${command}\n${error?.name ?? ''} ${error?.message ?? error}`);
  }

  run(program, on) {
    while (this.#program)
      this.#close();
    at('ide-program').hidden = false;
    if (SIZE)
      at('ide-bar').prepend(SIZE.element);
    // the IDE's text element, while a phone's keyboard writes in it (docs/adr/1779-*.md)
    const typing = document.activeElement?.matches('textarea') ? document.activeElement : null;
    return this.#run(program, on, { typing, grows: !!program.shell, back: 'the IDE', running: program.shell ? RUNNING + ' ' + STOPS : 'The program is running' });
  }

  runInside(program) {
    const ide = this.#program;
    if (!ide)
      return Promise.resolve(0);
    ide.frame.covered = true;
    // what was said of a start before is no longer true after this one
    this.#tells(ide, RUNNING);
    return this.#run(program, { started() {}, output() {} }, { below: ide, back: 'the IDE inside', running: 'The program of the IDE inside is running. Stop ends only this program.' });
  }

  #run(program, on, { below = null, typing = null, grows = false, back, running }) {
    return new Promise((end) => {
      const p = this.#program = { end, below, typing, grows, back, ended: false, status: 0, pressed: false, since: -Infinity };
      this.#cover();
      this.#bar(p, 'Stop', 'Starting');
      this.#messages();
      const over = (text) => {
        p.ended = true;
        p.cancel?.();
        this.#bar(p, 'Close', `${text}. Press a key to go back to ${back}.`);
        if (this.#program === p)
          at('ide-program').focus();
      };
      p.frame = new ProgramFrame(at('ide-screen'), program, {
        ...on,
        started: () => {
          // the frame has the focus now, and gets the end of a key that is held
          this.#key = '';
          this.#bar(p, 'Stop', running);
          on.started();
        },
        leave: () => at('ide-stop').focus(),
        pressed: () => {
          if (this.#program === p && !p.cancel)
            p.pressed = true;
        },
        ended: (code, frames) => {
          p.status = code & 255;
          if (frames && !code)
            this.#close(p);
          else
            over(code ? `The program ended with status ${code}` : 'The program ended');
        },
        crashed(text) {
          p.status = 1;
          over(MEMORY.test(text) ? NO_MEMORY : 'The program stopped by itself: ' + text);
        },
        failed(text, loading) {
          p.status = 1;
          over(loading ? text.slice(0, -1) : MEMORY.test(text) ? NO_MEMORY : 'Internal error: the browser cannot run the compiled program: ' + text);
        },
      });
      if (SIZE)
        p.frame.filled = SIZE.filled();
    });
  }

  buildingInside(cancel) {
    const ide = this.#program;
    ide.cancel = cancel;
    // keys that are pressed now are for nobody: neither for the IDE after the build nor for the one around it
    ide.frame.covered = true;
    at('ide-program').focus();
    this.#bar(ide, 'Stop', 'The IDE inside builds your program. Stop ends only the build.');
    return (text) => {
      ide.cancel = null;
      if (this.#program === ide)
        this.#returns(ide);
      this.#tells(ide, text || RUNNING);
    };
  }

  // whether there was a key or a click in the IDE inside, which counts once
  pressed() {
    const ide = this.#ide(), was = !!ide?.pressed;
    if (ide)
      ide.pressed = false;
    return was;
  }

  say(text) {
    const ide = this.#ide();
    if (ide)
      this.#tells(ide, text);
  }

  // the program that was started first
  #ide() {
    let p = this.#program;
    while (p?.below)
      p = p.below;
    return p;
  }

  #tells(ide, text) {
    if (!ide.ended)
      this.#bar(ide, 'Stop', `${text} ${STOPS}`);
  }

  #bar(p, ...bar) {
    p.bar = bar;
    if (this.#program === p)
      [at('ide-stop').textContent, at('ide-state').textContent] = bar;
  }

  // to the IDE that waited: the focus not before the key is up that closed the program over it
  #returns(ide) {
    ide.since = performance.now();
    ide.frame.covered = false;
    const back = () => {
      if (this.#program === ide && !ide.cancel)
        (ide.ended ? at('ide-program') : ide.frame).focus();
    };
    if (!this.#key)
      return back();
    at('ide-program').focus();
    // not in the event itself, where Firefox leaves the focus as it is
    window.addEventListener('keyup', () => setTimeout(back), { once: true, capture: true });
  }

  // removes a program, whether it has ended or not, and first what it has started
  #close(p = this.#program) {
    if (!p)
      return;
    while (this.#program !== p)
      this.#close();
    p.cancel?.();
    this.#program = p.below;
    this.#cover();
    p.frame.close();
    if (p.below) {
      this.#bar(p.below, ...p.below.bar);
      this.#returns(p.below);
    } else {
      if (this.#key)
        letGo(this.#key);
      this.#key = '';
      at('ide-program').hidden = true;
      if (SIZE)
        at('ide-files').append(SIZE.element);
      // a hidden element keeps the focus until the next rendering, and with it keys meant for the IDE
      document.activeElement?.blur();
      p.typing?.focus({ preventScroll: true });
      this.#messages();
    }
    p.end(p.status);
  }

  #box(text, button, status) {
    at('ide-text').textContent = text;
    at('ide-text').hidden = !text;
    at('ide-button').textContent = button;
    at('ide-status').textContent = status;
    at('ide-box').hidden = false;
  }
}
