// Runs a built program in a sandboxed frame (docs/adr/1731-*.md), for the page of tools/web-run/ and for the
// browser IDE (docs/adr/1711-*.md). The frame's side is program.js.
//
//   const frame = new ProgramFrame(element, { wasm, glue, args, files }, on);
//   frame.close();       // removes it, whatever the program does; nothing is called after that
//
// element gets the frame; the program is what program.js takes, and its wasm is moved to the frame. on has
// functions: started(); output() at the first text or frame; ended(code, frames), frames true when it showed a
// window; crashed(text) when the program
// stopped by itself in another way; failed(text) when it cannot start, after which the frame is gone.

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

  // the program's keys go to the frame
  get focused() {
    return this.#frame !== null && document.activeElement === this.#frame;
  }

  #failed(text) {
    this.close();
    this.#on.failed(text);
  }

  // Sandboxed without allow-same-origin: the frame has an origin of its own, so the program reaches
  // neither the page around it nor the storage and the cookies of this site.
  #show(element, tries) {
    const f = this.#frame = document.createElement('iframe');
    f.title = 'The running program';
    f.setAttribute('sandbox', 'allow-scripts');
    f.allow = 'autoplay; fullscreen; gamepad';
    // no keyboard, by a click either, before program.js takes the browser's keys
    f.inert = true;
    f.src = new URL('program/index.html', import.meta.url);
    const waits = () => this.#frame === f && !this.#started;
    // What the frame says is only taken when it has the form that program.js gives it: a program that got
    // hold of the frame's script could send anything.
    const hear = (m) => {
      const text = typeof m?.text === 'string' ? m.text.slice(0, 10000) : null;
      if (m?.state === 'failed' && text !== null) {
        this.#failed(text);
      } else if (waits()) {
        if (m?.state !== 'waiting')
          return;
        f.contentWindow.postMessage(this.#program, '*', [this.#program.wasm.buffer]);
        this.#started = true;
        this.#program = null;
        this.#on.started();
        f.inert = false;
        f.focus();
      } else if (m?.state === 'output') {
        this.#on.output();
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
    f.addEventListener('load', () => setTimeout(() => waits() && this.#failed('cannot load program/index.html or program/program.js'), 1000));
    // A stopped program that let nothing in may still run in the browser's process for such frames, and
    // this frame then waits behind it. The process ends when it has no frame: try again after a pause.
    setTimeout(() => {
      if (!waits())
        return;
      f.remove();
      setTimeout(() => {
        if (waits() && tries > 1)
          this.#show(element, tries - 1);
        else if (waits())
          this.#failed('its frame did not start');
      }, 2000);
    }, 4000);
    element.append(f);
  }
}
