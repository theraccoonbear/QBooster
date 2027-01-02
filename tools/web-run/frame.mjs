// Runs a built program in a sandboxed frame (docs/adr/1731-*.md), for the page of tools/web-run/ and for the
// browser IDE (docs/adr/1711-*.md). The frame's side is program.js.
//
//   const frame = new ProgramFrame(element, { wasm, glue, args, files, shell }, on);
//   frame.close();       // removes it, whatever the program does; nothing is called after that
//   frame.covered = true;   // it gets no key or click, until this is false again; the program goes on
//   frame.filled = true;    // its screen fills the frame (docs/adr/1959-*.md), until this is false again
//   frame.focus();
//
// element gets the frame; the program is what program.js takes, and its wasm is moved to the frame. on has
// functions: started(); output() at the first text, question or frame; leave() when the focus is to go from the
// program to the page's Stop; ended(code, frames), frames true when it showed a
// window; crashed(text) when the program stopped by itself in another way; failed(text, loading) when it cannot
// start, after which the frame is gone: loading is true when a file of the frame did not come, and text is then
// all there is to say; and with shell, pressed() at a key or a click in the frame, and ask(request, answer) for each request of it: anything the frame sends, to be
// checked by whoever takes it, and a function that gives it an answer.

// A phone's keyboard covers the lower part of the page and tells the frame nothing: only the visualViewport
// of the outermost page shrinks. box, which takes the whole page, keeps to the part that can be seen, and
// the frame in it with it (docs/adr/1779-*.md).
export function keepVisible(box) {
  const vv = window.visualViewport;
  if (!vv)
    return;
  const fit = () => {
    const covered = Math.abs(vv.scale - 1) < 0.01 && document.documentElement.clientHeight - vv.height > 100;
    const px = (n) => (covered ? n + 'px' : '');
    Object.assign(box.style, { position: covered ? 'fixed' : '', left: px(vv.offsetLeft), top: px(vv.offsetTop),
      right: covered ? 'auto' : '', bottom: covered ? 'auto' : '', width: px(vv.width), height: px(vv.height) });
  };
  for (const type of ['resize', 'scroll'])
    vv.addEventListener(type, fit);
}

export class ProgramFrame {
  #frame = null;
  #started = false;
  #filled = false;
  #program;
  #on;

  constructor(element, program, on) {
    this.#program = program;
    this.#on = on;
    this.#show(element, 3);
  }

  close() {
    this.#frame?.remove();
    this.#frame = null;
  }

  set covered(on) {
    if (this.#frame)
      this.#frame.inert = on;
  }

  set filled(on) {
    this.#filled = on;
    if (this.#frame && this.#started)
      this.#frame.contentWindow.postMessage({ filled: on }, '*');
  }

  focus() {
    this.#frame?.focus();
  }

  // the program's keys go to the frame
  get focused() {
    return this.#frame !== null && document.activeElement === this.#frame;
  }

  #failed(text) {
    this.close();
    this.#on.failed(text, false);
  }

  #missing(file) {
    this.close();
    this.#on.failed(`Cannot load ${file}, a part of this page that runs programs. Check the connection and start the program again.`, true);
  }

  // Sandboxed without allow-same-origin: the frame has an origin of its own, so the program reaches
  // neither the page around it nor the storage and the cookies of this site.
  #show(element, tries) {
    const f = this.#frame = document.createElement('iframe');
    f.title = 'The running program';
    f.setAttribute('sandbox', 'allow-scripts');
    // to every origin: that of the sandbox is not the address's, and Firefox then allows nothing to a bare name
    f.allow = 'autoplay *; fullscreen *; gamepad *';
    // no keyboard, by a click either, before program.js takes the browser's keys
    f.inert = true;
    f.src = new URL('program/index.html', import.meta.url);
    const waits = () => this.#frame === f && !this.#started;
    const patience = window.qbrtPatience ?? 30000;
    let limit, said = false;
    // in a new frame after a pause, when one is left
    const again = (left, pause, file) => {
      clearTimeout(limit);
      f.remove();
      setTimeout(() => {
        if (waits() && left > 0)
          this.#show(element, left);
        else if (waits())
          this.#missing(file);
      }, pause);
    };
    // a file that does not come is asked for once more
    const once = Math.min(tries, 2) - 1;
    // What the frame says is only taken when it has the form that program.js gives it: a program that got
    // hold of the frame's script could send anything.
    const hear = (m) => {
      said = true;
      const text = typeof m?.text === 'string' ? m.text.slice(0, 10000) : null;
      if (m?.state === 'failed' && text !== null) {
        this.#failed(text);
      } else if (waits()) {
        if (m?.state === 'loading') {
          clearTimeout(limit);
          limit = setTimeout(() => waits() && again(once, 0, 'program/page.js'), patience);
        } else if (m?.state === 'missing') {
          again(once, patience / 15, 'program/page.js');
        }
        if (m?.state !== 'waiting')
          return;
        clearTimeout(limit);
        f.contentWindow.postMessage({ ...this.#program, filled: this.#filled }, '*', [this.#program.wasm.buffer]);
        this.#started = true;
        this.#program = null;
        this.#on.started();
        f.inert = false;
        f.focus();
      } else if (m?.state === 'output') {
        this.#on.output();
      } else if (m?.state === 'leave') {
        // only the focus that the program has: nobody is taken away from another part of the page
        if (this.focused)
          this.#on.leave();
      } else if (m?.state === 'pressed') {
        this.#on.pressed?.();
      } else if (m?.state === 'ask' && Number.isSafeInteger(m.id)) {
        this.#on.ask?.(m.request, (answer) => {
          if (this.#frame === f)
            f.contentWindow.postMessage({ ...answer, answer: m.id }, '*');
        });
      } else if (m?.state === 'ended' && Number.isInteger(m.code)) {
        this.#on.ended(m.code, m.frames === true);
      } else if (m?.state === 'crashed' && text !== null) {
        this.#on.crashed(text);
      }
    };
    const listen = (e) => {
      if (this.#frame !== f)
        window.removeEventListener('message', listen);
      else if (e.source === f.contentWindow)
        hear(e.data);
    };
    window.addEventListener('message', listen);
    // it is there, and its script is not
    f.addEventListener('load', () => setTimeout(() => waits() && !said && again(once, 0, 'program/index.html or program/program.js'), 1000));
    // A stopped program that let nothing in may still run in the browser's process for such frames, and
    // this frame then waits behind it. The process ends when it has no frame: try again after a pause. The last
    // one gets the time that a slow connection needs.
    limit = setTimeout(() => waits() && again(tries - 1, Math.min(2000, patience), 'program/index.html or program/program.js'), tries > 1 ? Math.min(4000, patience) : patience);
    element.append(f);
  }
}
