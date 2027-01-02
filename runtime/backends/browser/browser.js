// The browser backend's page side (docs/adr/1066-*.md; the C half is
// browser.c), linked with --js-library by make TARGET=wasm BACKEND=browser.
//
// The page (web/index.html, web/page.js) loads the program and calls
// Module.qbrtStart(args) on the user's first gesture. From then on this file
// owns the stage (the element the program's "window" is), the canvas in it,
// the input listeners, the AudioContext and the host loop:
//
//   host loop: qbrt_browser_step runs the program to its next yield (a
//     promise under JSPI, a plain call under Asyncify). After a frame the next
//     step is at the next animation frame; after a wait, when the wait is
//     over (a timer); after a poll yield, at once but after the page's own
//     events (a message to itself, which no timer clamping delays).
//   frames: the canvas has the screen's size; it is placed in the stage the
//     way the sdl2 backend places the screen in its window (render() in
//     sdl2.c), or as large as the person has asked for (docs/adr/1959-*.md);
//     screen_place reports that placement for _MOUSEX/_MOUSEY. A program with
//     $RESIZE:ON or _RESIZE ON is told the size that its window has room for,
//     and its screen is drawn at the scale of that size (docs/adr/1701-*.md).
//   input: keydown/keyup through keys.js; pointer and wheel events on the
//     canvas as X11 buttons (a touch on it as the left button); focus
//     changes; gamepads by navigator.getGamepads; the touch controls
//     (touch.js) as one more gamepad, or for a program with a touch layout as
//     on-screen keys (docs/adr/1668-*.md), beside the part of the stage the
//     canvas is placed in; for a program that names none, the device's own
//     keyboard (keyboard.js, docs/adr/1779-*.md).
//   clipboard: what the program sets is offered to the system clipboard; a
//     paste by the user brings the system's text to the program
//     (docs/adr/1709-*.md).
//   message boxes: _MESSAGEBOX is a modal dialog element over the stage; while it is open no key,
//     pointer or gamepad is the program's, and all of them can answer it (docs/adr/1692-*.md).
//   audio: each pushed block becomes an AudioBuffer scheduled right after the
//     one before in its queue, voices 0 to 3 of SOUND and PLAY and then the raw
//     samples (docs/adr/1622-*.md); the raw frames still scheduled are _SNDRAWLEN's queue.
//   files: the directories the page keeps across visits are IDBFS mounts,
//     filled before the program starts and written back as it changes them
//     (docs/adr/1067-*.md).
addToLibrary({
  $qbrtWeb: {
    stage: null, canvas: null, ctx: null, image: null, w: 0, h: 0, shown: false,
    stretch: false, smooth: false, fsMode: 0, fsReq: -1, fsComing: 0, fsSmooth: 0, scale: 0,
    events: [], keys: null,
    audio: null, audioEnd: 0, audioEnds: [0, 0, 0, 0, 0], audioWaiting: [[], [], [], [], null], audioLast: [], audioStarts: [], audioFrom: 0, audioSeen: -1, audioSeenAt: 0,
    pads: new Map(), padIds: 0, padEvents: [], padsHold: false, blurred: false, touch: null,
    size: null, sharp: null,
    // the sizes for a program whose window can change (docs/adr/1701-*.md): base, that of its first screen; told, the one
    // it has had last; next, the one that waits, for the timer or in sizes, which poll_input empties; sizesGiven, how many it got
    resizes: false, base: null, told: null, next: null, sizes: [], sizeTimer: 0, sizesGiven: 0,
    waitStart: null, frames: 0, drawn: 0, lost: false, finished: false, exitCode: 0,
    wheelX: 0, wheelY: 0,
    hidden: false, wake: null,
    shell: null, shellStatus: null, otherTabs: null,
    pasted: null, clipOwn: false, clipWrites: 0,
    letGo: null, pace: null, given: 0,
    askLine: null, asked: null, line: null,
    box: null, boxAnswer: 0, boxText: null, boxKeys: null, padMute: new Map(),
  },

  // Where the screen goes in the box g: fill, as large as the box allows with the screen's aspect ratio; else a
  // window, of a whole number of device pixels per screen pixel.
  $qbrtWebFit__deps: ['$qbrtWeb'],
  $qbrtWebFit: (g, fill) => {
    var s = qbrtWeb, w = s.w, h = s.h;
    if (fill) {
      var sr = s.w / s.h;
      if (g.w / g.h > sr) { h = g.h; w = g.h * sr; } else { w = g.w; h = g.w / sr; }
    } else if (s.scale > 0) {
      // the page's ?scale=N: N page pixels per screen pixel
      w = s.w * s.scale; h = s.h * s.scale;
    } else {
      // a whole number of device pixels per screen pixel, at least one
      var dpr = window.devicePixelRatio || 1;
      var k = Math.max(1, Math.floor(Math.min(g.w * dpr / s.w, g.h * dpr / s.h)));
      w = s.w * k / dpr; h = s.h * k / dpr;
    }
    return { x: g.x + Math.floor((g.w - w) / 2), y: g.y + Math.floor((g.h - h) / 2), w: w, h: h };
  },

  // The box of an element of the page in the stage's pixels, no width when it is not shown
  $qbrtWebBox__deps: ['$qbrtWeb'],
  $qbrtWebBox: (e) => {
    var o = qbrtWeb.stage.getBoundingClientRect(), r = e.getBoundingClientRect();
    return { x: r.left - o.left, y: r.top - o.top, w: r.width, h: r.height };
  },
  $qbrtWebApart: (a, b) => !a.w || !b.w || a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y,

  // --- the window's size for a program with $RESIZE or _RESIZE ON (docs/adr/1701-*.md, The browser page) ---
  //
  // What the program is told follows from the page's own size and from the size of the program's first screen, and from
  // nothing that the program does later. So no answer of it can lead to another size.

  // The part of the stage that such a screen can have: without the strip for the buttons of page.js, whether they are
  // there or not, and above the link to the credits. null where nothing is left, or the stage is not shown
  $qbrtWebPart__deps: ['$qbrtWeb', '$qbrtWebBox'],
  $qbrtWebPart: () => {
    var s = qbrtWeb, g = { x: 0, y: 0, w: s.stage.clientWidth, h: s.stage.clientHeight };
    if (s.size && !s.size.whole()) {
      var strip = s.size.strip(), credits = document.getElementById('credits'), link = credits && qbrtWebBox(credits);
      if (strip && g.w > 1.6 * g.h) {
        g.w -= strip;
      } else if (strip) {
        g.y = strip;
        g.h -= strip;
      }
      if (link && link.w)
        g.h = Math.min(g.h, link.y - g.y);
    }
    return g.w > 0 && g.h > 0 ? g : null;
  },

  // How many of the page's pixels one of the program's has: 1, so that a browser's zoom makes letters larger; less where
  // the first screen would not fit, but 1 again where it would take less than a half, as letters could not be read; ?scale=N;
  // and more in a window of more than 4 million pixels, whose frames would take too long
  $qbrtWebUnit__deps: ['$qbrtWeb'],
  $qbrtWebUnit: (g) => {
    var s = qbrtWeb, most = Math.min(g.w / s.base.w, g.h / s.base.h), c = s.scale > 0 ? s.scale : most < 0.5 ? 1 : Math.min(1, most);
    return Math.max(c, Math.min(most, Math.sqrt(g.w * g.h / 4e6)));
  },

  // The size that goes with it, whole pixels and never below the first screen. (A quotient that is a whole number can
  // come out a little smaller.) In a flat or narrow part, where the first screen decides the unit, the long side ends at
  // the 4 million pixels
  $qbrtWebWanted__deps: ['$qbrtWeb', '$qbrtWebUnit'],
  $qbrtWebWanted: (g) => {
    var b = qbrtWeb.base, c = qbrtWebUnit(g);
    var side = (v, least, other) => Math.max(least, Math.min(32767, Math.floor(v / c + 0.01), Math.floor(4e6 / other)));
    var h = side(g.h, b.h, b.w), w = side(g.w, b.w, h);
    return [w, h];
  },

  // Whether the program has its own full screen, or goes into it or out of it, which takes the browser some time. (The
  // page's button makes the whole page full screen, not the stage.)
  $qbrtWebOwnFull__deps: ['$qbrtWeb'],
  $qbrtWebOwnFull: () => !!qbrtWeb.fsMode || qbrtWeb.fsComing > 0 || document.fullscreenElement === qbrtWeb.stage,

  // After each change of the page or of the program's state: a new size goes to the program when it has stayed for
  // 100 ms, and only the newest. Not while _RESIZE is off, in the program's own full screen or with touch controls
  $qbrtWebResize__deps: ['$qbrtWeb', '$qbrtWebPart', '$qbrtWebWanted', '$qbrtWebOwnFull'],
  $qbrtWebResize: () => {
    var s = qbrtWeb;
    // what waits is kept until the browser has answered the request, and not given meanwhile (poll_input)
    if (s.fsComing)
      return;
    var full = qbrtWebOwnFull(), part = qbrtWebPart();
    if (full)
      s.sizes = [];
    var size = !s.resizes || full || !part || s.touch && s.touch.enabled ? s.told : qbrtWebWanted(part);
    if (String(size) === String(s.next || s.told))
      return;
    clearTimeout(s.sizeTimer);
    s.sizes = [];
    s.next = String(size) === String(s.told) ? null : size;
    if (s.next)
      s.sizeTimer = setTimeout(() => { s.sizes = [size]; }, 100);
  },

  // The last size once more, for a program that has not taken it in: as of a window that goes back to its screen's size
  // and comes again, since a size that the window has already is no event. Only the page of a program that is known to
  // need it asks for this, and counts (tools/web-ide/commands.mjs)
  $qbrtWebResizeAgain__deps: ['$qbrtWeb', '$qbrtWebOwnFull'],
  $qbrtWebResizeAgain: () => {
    var s = qbrtWeb;
    if (s.resizes && !qbrtWebOwnFull() && !(s.touch && s.touch.enabled) && !s.next)
      s.sizes = [[s.w, s.h], s.told];
  },

  $qbrtWebLayout__deps: ['$qbrtWeb', '$qbrtWebFit', '$qbrtWebBox', '$qbrtWebApart', '$qbrtWebSpot', '$qbrtWebSharp', '$qbrtWebPart', '$qbrtWebUnit', '$qbrtWebResize'],
  $qbrtWebLayout: () => {
    var s = qbrtWeb, st = s.stage, cv = s.canvas;
    if (!st)
      return;
    var box = { x: 0, y: 0, w: st.clientWidth, h: st.clientHeight }, touch = !!(s.touch && s.touch.enabled);
    // the touch controls take their band; the screen goes in the rest
    if (touch)
      box = s.touch.layout(box.w, box.h);
    if (!cv || !s.w)
      return;
    // the size that the person has chosen (page.js, docs/adr/1959-*.md), when the program does not have the full screen
    var chosen = !s.fsMode && !!s.size && s.size.filled();
    // (with touch controls a window fills its part too: a phone has no room to spare)
    var fill = chosen || s.fsMode === 2 || s.stretch || touch && !(s.scale > 0);
    var at, part = null, full = false;
    // a screen of the size that the program was told, or one that fits as well, is drawn at the scale of that size, or at
    // the default's if that is larger; any other as ever. Also while _RESIZE is off for a time, as under a dialog of the
    // IDE: the screen stays where it is
    if ((s.resizes || s.sizesGiven) && !s.stretch && !s.fsMode && !touch)
      part = qbrtWebPart();
    if (part) {
      at = qbrtWebFit(box, false);
      var k = qbrtWebUnit(part), w, h;
      // (the default is never smaller than one of the device's pixels for each, which can be too large)
      if (at.w <= box.w + 0.5 && at.h <= box.h + 0.5)
        k = Math.max(k, at.w / s.w);
      w = s.w * k;
      h = s.h * k;
      if (w <= part.w + 0.5 && h <= part.h + 0.5)
        at = { x: part.x + Math.max(0, Math.floor((part.w - w) / 2)), y: part.y + Math.max(0, Math.floor((part.h - h) / 2)), w: w, h: h };
      // to fill the window would make it larger by less than 3%: there is nothing to choose
      // (but a screen that the window cuts off is made smaller by it)
      var more = Math.min((part.w + 0.5) / at.w, (part.h + 0.5) / at.h);
      full = more >= 1 && more < 1.03;
      chosen = chosen && !full;
      fill = chosen;
    }
    if (part && !chosen) {
      // at is its place
    } else if (touch && s.touch.view && s.fsMode !== 1) {
      at = s.touch.view(box, s.w, s.h, chosen ? 0 : s.scale);
      at = { x: Math.floor(at.x), y: Math.floor(at.y), w: at.w, h: at.h };
    } else {
      at = s.fsMode === 1 ? box : qbrtWebFit(box, fill);
    }
    if (s.size) {
      // the page's link to the credits stays clear of a screen that fills the window; full screen has neither it nor the
      // name of the build where they would be over the screen
      var [credits, mech] = ['credits', 'mech'].map((id) => document.getElementById(id));
      if (chosen && credits && !touch && !s.size.whole() && !qbrtWebApart(at, qbrtWebBox(credits))) {
        box.h = qbrtWebBox(credits).y;
        at = qbrtWebFit(box, fill);
      }
      at = qbrtWebSpot(box, at, fill, chosen, touch, full);
      for (var e of [credits, mech])
        if (e)
          e.style.visibility = (chosen || part) && !qbrtWebApart(at, qbrtWebBox(e)) ? 'hidden' : '';
    }
    cv.style.left = at.x + 'px';
    cv.style.top = at.y + 'px';
    cv.style.width = at.w + 'px';
    cv.style.height = at.h + 'px';
    cv.style.imageRendering = s.smooth || s.fsMode && s.fsSmooth ? 'auto' : 'pixelated';
    qbrtWebSharp(at, (chosen || !!part) && !s.smooth);
    qbrtWebResize();
  },

  // The place of the page's two size buttons (page.js, docs/adr/1959-*.md), beside the screen at `at` and all else
  // that can be pressed: a corner that is free. Where none is, the screen makes room for them in its box, at the side
  // or above, whichever leaves it larger. The default never gets smaller for that: then they lie over a corner of the
  // screen (over: page.js lets them fade). In full screen, which is all the screen's, they are hidden.
  // Returns the screen's place.
  $qbrtWebSpot__deps: ['$qbrtWeb', '$qbrtWebFit', '$qbrtWebBox', '$qbrtWebApart'],
  $qbrtWebSpot: (box, at, fill, chosen, touch, full) => {
    var s = qbrtWeb, M = 4;
    // the one that fills the window is of no use where the screen does that anyway
    var room = s.size.room(!(s.scale > 0) && (touch || s.stretch) || full, !!touch);
    if (!room)
      return at;
    if (s.fsMode || touch && s.touch.state && s.touch.state !== 'closed') {
      s.size.put(null);
      return at;
    }
    var taken = Array.from(document.querySelectorAll('#stage [data-control], #credits, #mech'), qbrtWebBox);
    var free = (p, screen) => taken.concat([screen]).every((b) => qbrtWebApart(p, b));
    // up: one button above the other
    var corner = (b, right, low, up) => {
      var w = up ? room.short : room.long, h = up ? room.long : room.short;
      return { x: right ? b.x + b.w - w - M : b.x + M, y: low ? b.y + b.h - h - M : b.y + M, w: w, h: h, up: up };
    };
    for (var b of touch ? [{ x: 0, y: 0, w: s.stage.clientWidth, h: s.stage.clientHeight }, box] : [box])
      for (var [right, low] of [[true, false], [true, true], [false, false], [false, true]])
        for (var up of [false, true]) {
          var p = corner(b, right, low, up);
          if (free(p, at)) {
            s.size.put(p);
            return at;
          }
        }
    if (s.size.whole() || !chosen && s.scale > 0) {
      s.size.put(null);
      return at;
    }
    var side = room.short + 2 * M;
    var best = touch && s.touch.view ? null : [[{ x: box.x, y: box.y, w: box.w - side, h: box.h }, true], [{ x: box.x, y: box.y + side, w: box.w, h: box.h - side }, false]]
      .map(([b, up]) => ({ at: qbrtWebFit(b, fill), spot: corner(box, true, false, up) }))
      .filter((c) => free(c.spot, c.at) && (chosen || c.at.w >= at.w)).sort((a, b) => b.at.w - a.at.w)[0];
    if (best) {
      s.size.put(best.spot);
      return best.at;
    }
    var over = [[true, false], [true, true], [false, false], [false, true]].map(([right, low]) => corner(box, right, low, false))
      .find((p) => free(p, { w: 0 }));
    s.size.put(over ? Object.assign(over, { over: true }) : null);
    return at;
  },

  // A screen that fills its box has as a rule no whole number of device pixels per pixel. Then a second canvas lies
  // over it, with each pixel drawn as n by n, and the browser makes that one smaller, smoothly: letters keep strokes
  // of even width, and only edges are soft, by less than a device pixel (docs/adr/1959-*.md).
  $qbrtWebSharp__deps: ['$qbrtWeb', '$qbrtWebSharpen'],
  $qbrtWebSharp: (at, on) => {
    var s = qbrtWeb, cv = s.canvas, k = at.w * (window.devicePixelRatio || 1) / s.w, n = 0;
    if (on && Math.abs(k - Math.round(k)) * s.w >= 0.5) {
      n = Math.ceil(k);
      // 16 million pixels at most: 64 MB
      while (n > 1 && n * n * s.w * s.h > 16e6)
        n--;
    }
    if (n === 1)
      cv.style.imageRendering = 'auto';
    if (n < 2) {
      if (s.sharp) {
        s.sharp.canvas.remove();
        s.sharp = null;
      }
      return;
    }
    if (!s.sharp) {
      var c = document.createElement('canvas');
      c.style.cssText = 'position: absolute; pointer-events: none';
      c.addEventListener('contextrestored', () => { s.lost = true; });
      cv.after(c);
      s.sharp = c.getContext('2d', { alpha: false });
    }
    var over = s.sharp.canvas;
    for (var p of ['left', 'top', 'width', 'height', 'visibility'])
      over.style[p] = cv.style[p];
    if (over.width !== n * s.w || over.height !== n * s.h) {
      over.width = n * s.w;
      over.height = n * s.h;
      s.sharp.imageSmoothingEnabled = false;
    }
    qbrtWebSharpen();
  },

  $qbrtWebSharpen__deps: ['$qbrtWeb'],
  $qbrtWebSharpen: () => {
    var s = qbrtWeb;
    if (s.sharp)
      s.sharp.drawImage(s.canvas, 0, 0, s.sharp.canvas.width, s.sharp.canvas.height);
  },

  // A pointer position as the program's window pixel. The window is the
  // canvas's box, measured in screen pixels however large the page draws
  // it: so a window pixel is the screen pixel under the pointer (beyond the
  // edges outside it), as in a desktop window at 1:1, and the mouse
  // device's axes (the window pixel over the screen's size) come out as
  // there.
  $qbrtWebPoint__deps: ['$qbrtWeb'],
  $qbrtWebPoint: (e) => {
    var cv = qbrtWeb.canvas, r = cv.getBoundingClientRect();
    if (!r.width || !r.height)
      return [0, 0];
    return [Math.floor((e.clientX - r.left) * cv.width / r.width),
            Math.floor((e.clientY - r.top) * cv.height / r.height)];
  },

  // The events wait here until the program reads input, as a window's wait in
  // the program's own buffers (libqb's, which hold 8191 _KEYHIT codes, so the
  // queue must not be the smaller one: runtime/tests/browser/early_keys.bas).
  // Pointer moves, which a pointer over the page makes without end, stop being
  // taken at 1024 waiting events so that they cannot crowd keys out.
  // Marks among them hold back what stands behind: { until } a key that pastes,
  // { turn } and { hold } the keys of typed text, { finger } a finger's press
  // and its release (keyboard.js, Pace).
  $qbrtWebQueue__deps: ['$qbrtWeb'],
  $qbrtWebQueue: (type, code, value, mods, x, y) => {
    var n = qbrtWeb.events.length;
    if (n < (type === 3 ? 1024 : 65536))
      qbrtWeb.events.push([type, code, value, mods, x | 0, y | 0]);
  },

  // A full-screen request needs a user gesture: one that fails waits for the
  // next key or click. Not under a message box, which the stage would then cover.
  $qbrtWebFullscreen__deps: ['$qbrtWeb', '$qbrtWebLayout'],
  $qbrtWebFullscreen: () => {
    var s = qbrtWeb, req = s.fsReq;
    if (req < 0 || !s.stage || s.box)
      return;
    var inFs = document.fullscreenElement === s.stage;
    if (req === 0) {
      // not before the browser has answered: until then there is nothing to leave
      if (s.fsComing)
        return;
      s.fsReq = -1;
      if (inFs)
        document.exitFullscreen().catch(() => {});
      s.fsMode = 0;
      qbrtWebLayout();
      return;
    }
    if (inFs) {
      s.fsReq = -1;
      s.fsMode = req;
      qbrtWebLayout();
      return;
    }
    if (!s.stage.requestFullscreen)
      return;
    // without a key or a click the browser refuses, and each frame asks again: that must not hold back the sizes
    var coming = navigator.userActivation && !navigator.userActivation.isActive ? 0 : 1;
    s.fsComing += coming;
    s.stage.requestFullscreen().then(() => {
      s.fsComing -= coming;
      if (s.fsReq === req) {
        s.fsReq = -1;
        s.fsMode = req;
      }
      // keep Escape for the program while full screen (Chromium: holding
      // it leaves full screen)
      if (navigator.keyboard && navigator.keyboard.lock)
        navigator.keyboard.lock(['Escape']).catch(() => {});
      qbrtWebLayout();
      if (s.fsReq === 0)
        qbrtWebFullscreen();
    }, () => {
      s.fsComing -= coming;
      if (coming)
        qbrtWebLayout();
      if (s.fsReq === 0)
        qbrtWebFullscreen();
    });
  },

  // Ctrl+V (Command+V on a Mac), with Shift or not, and Shift+Insert: the keys
  // a browser pastes on. It goes by the letter of the keyboard layout, and by
  // the key's place where the layout has no Latin letters.
  $qbrtWebPasteKey: (e) => {
    if (e.altKey)
      return false;
    if (e.ctrlKey || e.metaKey)
      return e.key === 'v' || e.key === 'V' || e.code === 'KeyV' && e.key.charCodeAt(0) > 127;
    return e.shiftKey && e.key === 'Insert';
  },

  $qbrtWebListen__deps: ['$qbrtWeb', '$qbrtWebQueue', '$qbrtWebPoint', '$qbrtWebLayout', '$qbrtWebFullscreen', '$qbrtWebPadsHold', '$qbrtWebPasteKey'],
  $qbrtWebListen: () => {
    var s = qbrtWeb, cv = s.canvas;
    s.keys = new qbrtKeys.State();
    var key = (e) => {
      if (e.isComposing)
        return;
      if (qbrtWebPasteKey(e)) {
        // left to the browser, which answers it with a paste event: the key
        // waits in the queue for that event, so that a program that pastes on
        // it finds the text (a browser that sends none holds it for 100 ms)
        if (e.type === 'keydown')
          s.events.push({ until: performance.now() + 100 });
      } else {
        e.preventDefault();
      }
      for (var k of s.keys.event(e))
        qbrtWebQueue(1, k[0], k[1], k[2], 0, 0);
      qbrtWebFullscreen();
    };
    // the page is the program's window: its keys and its focus
    window.addEventListener('keydown', key);
    window.addEventListener('keyup', key);
    window.addEventListener('paste', (e) => {
      var text = e.clipboardData ? e.clipboardData.getData('text/plain') : '';
      if (text && !s.clipOwn)
        s.pasted = text;
      var wait = s.events.find((w) => w.until > 0);
      if (wait)
        wait.until = 0;
    });
    window.addEventListener('focus', () => {
      s.blurred = false;
      if (s.box)
        s.box.enter();
      qbrtWebPadsHold();
      qbrtWebQueue(2, 0, 1, 0, 0, 0);
    });
    window.addEventListener('blur', () => {
      s.blurred = true;
      s.clipOwn = false; // another program may set the system clipboard now
      qbrtWebPadsHold();
      qbrtWebQueue(2, 0, 0, 0, 0, 0);
    });
    // The buttons held, from PointerEvent.buttons (1 left, 2 right, 4 middle,
    // 8 back, 16 forward), as X11's numbers: a pointer event reports a
    // press or release of a second button held with the first only in its
    // buttons, so each change of that mask is a press or a release.
    var bits = [[1, 1], [4, 2], [2, 3], [8, 8], [16, 9]];
    var held = 0, lastMove = null, owner = null;
    // By pointerId, a mouse or a pen: the buttons that were down when a message box opened, or went down while
    // it was open. They are not the program's until they are up.
    var stale = new Map();
    for (var type of ['pointerdown', 'pointermove', 'pointerup', 'pointercancel'])
      window.addEventListener(type, (e) => {
        var still = s.box ? e.buttons : stale.get(e.pointerId) & e.buttons;
        if (still)
          stale.set(e.pointerId, still);
        else
          stale.delete(e.pointerId);
      }, true);
    var moveTo = (p) => {
      if (!lastMove || lastMove[0] !== p[0] || lastMove[1] !== p[1]) {
        lastMove = p;
        qbrtWebQueue(3, 0, 0, 0, p[0], p[1]);
      }
    };
    // A press where the pointer was not last reported (a touch: a finger
    // has no position before it lands) comes after a motion there, as an X
    // server emulates the pointer from a touch screen.
    var pointer = (e) => {
      var p = qbrtWebPoint(e);
      var now = e.buttons & ~stale.get(e.pointerId);
      if (e.type === 'pointermove' || e.type === 'pointerdown' && (now & ~held))
        moveTo(p);
      if (e.pointerType === 'touch' && now !== held)
        s.events.push({ finger: true });
      for (var [bit, x11] of bits)
        if ((now ^ held) & bit)
          qbrtWebQueue(4, x11, now & bit ? 1 : 0, 0, p[0], p[1]);
      held = now;
    };
    // Over the canvas, and anywhere while a button pressed on it is held, as
    // X11 reports the pointer to the window (pointer capture, where the
    // browser gives it, also brings moves from outside the page). There is
    // one pointer: while a button is held, only the pointer that pressed it
    // (another finger, or one on the touch controls, is not the mouse); a
    // touch counts only while it is down.
    var mine = (e) => !s.box && (held !== 0 ? e.pointerId === owner : e.target === cv && e.pointerType !== 'touch');
    window.addEventListener('pointermove', (e) => {
      if (mine(e))
        pointer(e);
    });
    // everything held is released, where the pointer was last
    s.letGo = () => {
      var p = lastMove || [0, 0];
      if (s.box && held)
        stale.set(owner, held);
      for (var [bit, x11] of bits)
        if (held & bit)
          qbrtWebQueue(4, x11, 0, 0, p[0], p[1]);
      held = 0;
    };
    // a pointer the browser takes back (a gesture) releases what it held
    window.addEventListener('pointercancel', (e) => {
      if (held !== 0 && e.pointerId === owner)
        s.letGo();
    });
    cv.addEventListener('pointerdown', (e) => {
      if (s.box || held !== 0 && e.pointerId !== owner)
        return;
      owner = e.pointerId;
      try {
        cv.setPointerCapture(e.pointerId);
      } catch (err) {
        // no capture: the window's events above still come
      }
      pointer(e);
      e.preventDefault();
      qbrtWebFullscreen();
    });
    window.addEventListener('pointerup', (e) => {
      if (mine(e)) {
        pointer(e);
        e.preventDefault();
      }
    });
    // no middle-button scrolling, no context menu, no back and forward
    cv.addEventListener('mousedown', (e) => e.preventDefault());
    cv.addEventListener('mouseup', (e) => e.preventDefault());
    cv.addEventListener('contextmenu', (e) => e.preventDefault());
    // A wheel step is a press and a release of 4 (up), 5 (down), 6 (left)
    // or 7 (right). The DOM gives distances: a step per 100 pixels, 3 lines
    // or one page, carried over between events.
    cv.addEventListener('wheel', (e) => {
      var p = qbrtWebPoint(e);
      var unit = e.deltaMode === 1 ? 3 : e.deltaMode === 2 ? 1 : 100;
      s.wheelY += e.deltaY / unit;
      s.wheelX += e.deltaX / unit;
      var steps = (acc, neg, pos) => {
        while (Math.abs(acc) >= 1) {
          var b = acc < 0 ? neg : pos;
          qbrtWebQueue(4, b, 1, 0, p[0], p[1]);
          qbrtWebQueue(4, b, 0, 0, p[0], p[1]);
          acc -= Math.sign(acc);
        }
        return acc;
      };
      s.wheelY = steps(s.wheelY, 4, 5);
      s.wheelX = steps(s.wheelX, 6, 7);
      e.preventDefault();
    }, { passive: false });
    window.addEventListener('resize', qbrtWebLayout);
    document.addEventListener('fullscreenchange', () => {
      if (document.fullscreenElement !== s.stage && s.fsMode) {
        s.fsMode = 0;
        // the page's own full screen can be below the program's (docs/adr/1959-*.md)
        if (!document.fullscreenElement && navigator.keyboard && navigator.keyboard.unlock)
          navigator.keyboard.unlock();
      }
      qbrtWebLayout();
    });
  },

  // --- the calls browser.c makes ------------------------------------------

  qbrt_browser_js_present__deps: ['$qbrtWeb', '$qbrtWebLayout', '$qbrtWebFullscreen', '$qbrtWebSharpen'],
  // same: the frame is the one the canvas has
  qbrt_browser_js_present: (bgra, w, h, same) => {
    var s = qbrtWeb;
    if (!s.canvas)
      return;
    s.base = s.base || { w: w, h: h };
    s.told = s.told || [w, h];
    if (w !== s.w || h !== s.h || !s.image) {
      s.canvas.width = w;
      s.canvas.height = h;
      s.w = w;
      s.h = h;
      s.image = s.ctx.createImageData(w, h);
      qbrtWebLayout();
    }
    if (!same || s.lost) {
      // BGRA (0xAARRGGBB little-endian) to the canvas's RGBA, opaque: the
      // window shows no alpha (sdl2.c: SDL_BLENDMODE_NONE)
      var src = HEAPU32.subarray(bgra >> 2, (bgra >> 2) + w * h);
      var dst = new Uint32Array(s.image.data.buffer);
      for (var i = 0; i < src.length; i++) {
        var p = src[i];
        dst[i] = 0xFF000000 | (p & 0xFF00) | ((p >> 16) & 0xFF) | ((p & 0xFF) << 16);
      }
      s.ctx.putImageData(s.image, 0, 0);
      qbrtWebSharpen();
      s.lost = false;
      s.drawn++;
    }
    s.frames++;
    if (!s.shown) {
      s.shown = true;
      s.canvas.style.visibility = 'visible';
      qbrtWebLayout();
      if (s.onFirstFrame)
        s.onFirstFrame();
    }
    qbrtWebFullscreen();
  },

  // the text cursor of the frame just shown, for the phone's keyboard
  qbrt_browser_js_cursor__deps: ['$qbrtWeb'],
  qbrt_browser_js_cursor: (shown, x, y, w, h) => {
    var t = qbrtWeb.touch;
    if (t && t.cursorAt)
      t.cursorAt(shown ? [x, y, w, h] : null);
  },

  qbrt_browser_js_poll_input__deps: ['$qbrtWeb'],
  qbrt_browser_js_poll_input: (out) => {
    var s = qbrtWeb, q = s.events, size = s.fsComing ? null : s.sizes.shift();
    // before every key, as what the program draws for the key may go by it
    if (size) {
      HEAP32.set([5, 0, 0, 0, size[0], size[1]], out >> 2); // QBRT_EV_RESIZE
      if (size === s.next) {
        s.told = size;
        s.next = null;
        s.sizesGiven++;
        if (s.shell && s.shell.resized)
          s.shell.resized();
      }
      return 1;
    }
    while (q.length && !Array.isArray(q[0])) {
      var until = q[0].until;
      if (until === undefined ? s.pace.waits(q) : until > performance.now())
        return 0; // the next key waits for its turn, or for its paste event
      if (until !== undefined)
        q.shift();
    }
    var e = q.shift();
    if (!e)
      return 0;
    s.given = performance.now();
    HEAP32.set(e, out >> 2);
    return 1;
  },

  // Each change of a pad's buttons and axes from what the runtime holds (p's
  // buttons and axes, all zero for a pad just added: the runtime's device
  // starts there) to now's, as controller events; p then holds now's.
  // Buttons are 0 or 1.
  $qbrtWebPadSync__deps: ['$qbrtWeb'],
  $qbrtWebPadSync: (p, now) => {
    now.buttons.forEach((v, i) => {
      if (v !== p.buttons[i]) {
        p.buttons[i] = v;
        qbrtWeb.padEvents.push([3, p.id, i, v, 0, 0, 0, 0]);
      }
    });
    now.axes.forEach((v, i) => {
      if (v !== p.axes[i]) {
        p.axes[i] = v;
        qbrtWeb.padEvents.push([4, p.id, i, v, 0, 0, 0, 0]);
      }
    });
  },

  // Everything the runtime holds for p back to zero, as events.
  $qbrtWebPadRelease__deps: ['$qbrtWebPadSync'],
  $qbrtWebPadRelease: (p) => {
    qbrtWebPadSync(p, { buttons: p.buttons.map(() => 0), axes: p.axes.map(() => 0) });
  },

  // The pads and the touch controls let go (the page lost focus or is hidden:
  // $qbrtWebListen, $qbrtWebHidden; or a message box is open) or not (it is back). The pads are not read
  // again until the page is back: their state is then reported from zero.
  $qbrtWebPadsHold__deps: ['$qbrtWeb', '$qbrtWebPadRelease'],
  $qbrtWebPadsHold: () => {
    var s = qbrtWeb;
    s.padsHold = s.blurred || s.hidden || !!s.box;
    if (!s.padsHold)
      return;
    for (var p of s.pads.values())
      qbrtWebPadRelease(p);
    if (s.touch)
      s.touch.release();
  },

  // The connected gamepads: none where the page may not read them, as in a frame whose page does not allow it,
  // which the browser says with an exception
  $qbrtWebGamepads: () => {
    try {
      return Array.from(navigator.getGamepads ? navigator.getGamepads() : []).filter((g) => g && g.connected);
    } catch (e) {
      return [];
    }
  },

  // Gamepads, as the platform's controller events (docs/adr/1498-*.md): a pad
  // that appears is added, then everything it holds is reported as changes
  // from zero, then each change of a button or an axis is an event. A pad
  // whose mapping is "standard" is the touch controls' pad (touch.js,
  // fromStandard): 11 buttons and 8 axes numbered as qb64pe numbers an Xbox
  // 360 pad on Linux. Any other pad keeps the browser's own order and values
  // (a button 0 or 1 by pressed). A pad that goes, or is replaced by another
  // with another id at its index, first has everything released; so has every
  // pad when the page loses focus or is hidden, and nothing is read until it
  // is back (the pad's held state is then reported afresh).
  qbrt_browser_js_pad_poll__deps: ['$qbrtWeb', '$qbrtWebGamepads', '$stringToUTF8', '$qbrtWebPadSync', '$qbrtWebPadRelease'],
  qbrt_browser_js_pad_poll: (out, name, cap) => {
    var s = qbrtWeb;
    if (!s.padEvents.length && !s.padsHold) {
      var seen = new Set();
      for (var g of qbrtWebGamepads()) {
        seen.add(g.index);
        var p = s.pads.get(g.index);
        var std = g.mapping === 'standard';
        // what was down when a message box closed is up for the program until it is released
        var mute = s.padMute.get(g.index);
        var buttons = Array.from(g.buttons, (b, i) => {
          if (mute && !b.pressed)
            mute.delete(i);
          return mute && mute.has(i) ? { pressed: false, value: 0 } : b;
        });
        var now = std ? qbrtTouch.fromStandard({ buttons: buttons, axes: g.axes })
                      : { buttons: buttons.map((b) => b.pressed ? 1 : 0), axes: Array.from(g.axes) };
        if (!p || p.gid !== g.id || p.std !== std) {
          if (p) {
            qbrtWebPadRelease(p);
            s.padEvents.push([2, p.id, 0, 0, 0, 0, 0, 0]);
          }
          var m = /Vendor: ([0-9a-f]{4}) Product: ([0-9a-f]{4})/i.exec(g.id) ||
                  /^([0-9a-f]{4})-([0-9a-f]{4})-/i.exec(g.id);
          p = { id: s.padIds++, gid: g.id, std: std, buttons: now.buttons.map(() => 0), axes: now.axes.map(() => 0) };
          s.pads.set(g.index, p);
          s.padEvents.push([1, p.id, 0, 0, now.buttons.length, now.axes.length,
                            m ? parseInt(m[1], 16) : 0, m ? parseInt(m[2], 16) : 0, g.id]);
        }
        qbrtWebPadSync(p, now);
      }
      for (var [idx, p2] of Array.from(s.pads))
        if (!seen.has(idx)) {
          s.pads.delete(idx);
          s.padMute.delete(idx);
          qbrtWebPadRelease(p2);
          s.padEvents.push([2, p2.id, 0, 0, 0, 0, 0, 0]);
        }
    }
    var e = s.padEvents.shift();
    if (!e)
      return 0;
    HEAPF32.set(e.slice(0, 8), out >> 2);
    stringToUTF8(e[8] || '', name, cap);
    return 1;
  },

  // _TITLE: the page's title, in place of the one page.js took from config.js (docs/adr/1337-*.md)
  qbrt_browser_js_title__deps: ['$UTF8ToString'],
  qbrt_browser_js_title: (title) => {
    document.title = UTF8ToString(title);
  },

  // _CLIPBOARD$ = text$: offered to the system clipboard. The browser may
  // refuse (no recent key or click, no permission, a page not served over
  // HTTPS), and the text may not be UTF-8, which leaves the clipboard empty.
  // The program's text is then not what a paste event brings, so until the page
  // loses the focus, when another program can copy, the program keeps its own.
  qbrt_browser_js_clipboard_set__deps: ['$qbrtWeb'],
  qbrt_browser_js_clipboard_set: (ptr) => {
    var s = qbrtWeb, end = ptr, n = ++s.clipWrites, text = '', valid = true;
    while (HEAPU8[end])
      end++;
    try {
      text = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(HEAPU8.slice(ptr, end));
    } catch (e) {
      valid = false;
    }
    s.pasted = null;
    s.clipOwn = true;
    if (navigator.clipboard && navigator.clipboard.writeText)
      navigator.clipboard.writeText(text).then(() => {
        if (valid && n === s.clipWrites)
          s.clipOwn = false;
      }, () => {});
  },

  // A text pasted since the last call, malloc'ed, or 0. Reading the system
  // clipboard at any other time would ask the user for a permission.
  qbrt_browser_js_clipboard_pasted__deps: ['$qbrtWeb', '$stringToNewUTF8'],
  qbrt_browser_js_clipboard_pasted: () => {
    var text = qbrtWeb.pasted;
    qbrtWeb.pasted = null;
    return text === null ? 0 : stringToNewUTF8(text);
  },

  // _ICON: the page's favicon, a PNG of the image (BGRA, 0xAARRGGBB little-endian, to RGBA with its alpha)
  qbrt_browser_js_icon__deps: ['$qbrtWeb'],
  qbrt_browser_js_icon: (bgra, w, h) => {
    var c = document.createElement('canvas');
    c.width = w;
    c.height = h;
    var ctx = c.getContext('2d');
    var image = ctx.createImageData(w, h);
    var src = HEAPU32.subarray(bgra >> 2, (bgra >> 2) + w * h);
    var dst = new Uint32Array(image.data.buffer);
    for (var i = 0; i < src.length; i++) {
      var p = src[i];
      dst[i] = (p & 0xFF000000) | (p & 0xFF00) | ((p >> 16) & 0xFF) | ((p & 0xFF) << 16);
    }
    ctx.putImageData(image, 0, 0);
    var link = document.querySelector("link[rel~='icon']");
    if (!link) {
      link = document.createElement('link');
      link.rel = 'icon';
      document.head.appendChild(link);
    }
    link.type = 'image/png';
    link.href = c.toDataURL('image/png');
  },

  // mode: 0 _RESIZE OFF, 1 $RESIZE:ON, 2 STRETCH, 3 SMOOTH (stretch, filtered)
  qbrt_browser_js_resize__deps: ['$qbrtWeb', '$qbrtWebLayout'],
  qbrt_browser_js_resize: (mode) => {
    qbrtWeb.resizes = mode > 0;
    qbrtWeb.stretch = mode >= 2;
    qbrtWeb.smooth = mode === 3;
    qbrtWebLayout();
  },

  qbrt_browser_js_fullscreen_request__deps: ['$qbrtWeb'],
  qbrt_browser_js_fullscreen_request: (mode, smooth) => {
    qbrtWeb.fsReq = mode;
    qbrtWeb.fsSmooth = smooth;
  },

  qbrt_browser_js_fullscreen_mode__deps: ['$qbrtWeb'],
  qbrt_browser_js_fullscreen_mode: () => qbrtWeb.fsMode,

  // the screen's size (docs/adr/1343-*.md), 0 where there is no screen object (a worker, a test page)
  qbrt_browser_js_desktop_width: () => (typeof screen !== 'undefined' ? screen.width | 0 : 0),
  qbrt_browser_js_desktop_height: () => (typeof screen !== 'undefined' ? screen.height | 0 : 0),

  // the window pixels are screen pixels ($qbrtWebPoint)
  qbrt_browser_js_screen_place__deps: ['$qbrtWeb'],
  qbrt_browser_js_screen_place: (out) => {
    if (!qbrtWeb.shown)
      return 0;
    HEAPF32.set([0, 0, 1, 1], out >> 2);
    return 1;
  },

  qbrt_browser_js_sleep_end__deps: ['$qbrtWeb'],
  qbrt_browser_js_sleep_end: (ms) => {
    var from = qbrtWeb.waitStart === null ? performance.now() : qbrtWeb.waitStart;
    qbrtWeb.waitStart = null;
    return from + ms;
  },

  qbrt_browser_js_audio_rate__deps: ['$qbrtWeb'],
  qbrt_browser_js_audio_rate: () => qbrtWeb.audio ? qbrtWeb.audio.sampleRate : 0,

  // Seconds on the AudioContext's clock. A browser may hold currentTime still while a script runs: to a
  // time that has not moved, the time since it was first seen is added.
  $qbrtAudioNow__deps: ['$qbrtWeb'],
  $qbrtAudioNow: () => {
    var s = qbrtWeb, t = s.audio.currentTime, wall = performance.now();
    if (t !== s.audioSeen || s.audio.state !== 'running') {
      s.audioSeen = t;
      s.audioSeenAt = wall;
    }
    return s.audioSeen + (wall - s.audioSeenAt) / 1000;
  },

  // Prepares a block for its queue; qbrt_browser_js_audio_start starts all that are prepared.
  qbrt_browser_js_audio_push__deps: ['$qbrtWeb', '$qbrtAudioNow'],
  qbrt_browser_js_audio_push: (queue, samples, frames) => {
    var a = qbrtWeb.audio, now = qbrtAudioNow(), at = qbrtWeb.audioEnds[queue], waiting = qbrtWeb.audioWaiting[queue];
    // A voice's blocks that are not due yet are joined, so that a program that starts many short sounds
    // leaves few sources waiting: each is at least twice as long as the next
    var before = [], n = frames;
    if (waiting) {
      while (waiting.length && waiting[0].at <= now)
        waiting.shift();
      for (var last; (last = waiting[waiting.length - 1]) && last.at > now + 0.1 && last.buf.length < 2 * n; waiting.pop()) {
        last.node.stop();
        last.node.disconnect();
        before.unshift(last.buf);
        n += last.buf.length;
        at = last.at;
      }
    }
    var buf = a.createBuffer(2, n, a.sampleRate), l = buf.getChannelData(0), r = buf.getChannelData(1), src = samples >> 2, to = 0;
    for (var b of before) {
      l.set(b.getChannelData(0), to);
      r.set(b.getChannelData(1), to);
      to += b.length;
    }
    for (var i = 0; i < frames; i++) {
      l[to + i] = HEAPF32[src + 2 * i];
      r[to + i] = HEAPF32[src + 2 * i + 1];
    }
    var node = a.createBufferSource();
    node.buffer = buf;
    node.connect(a.destination);
    qbrtWeb.audioStarts.push({ queue, node, buf, at });
  },

  // Each block starts when its queue has played what it holds. Queues that have nothing left start
  // together: at one moment, far enough ahead that the audio thread, which works through a device's
  // buffer at a time, does not pass it before the last of them is started. All start on a whole frame: at a
  // part of one Chrome reckons a last sample beyond the block's own, up to three times as loud. A voice that
  // starts alone has no time ahead and can begin some milliseconds late. The raw samples get 12.5 ms: their
  // blocks are one wave, in which a late one leaves a step, which clicks. Where a block is late all the same the
  // next one ends it, or the two would be heard together for as long; the end is set before the start, which
  // may be late itself.
  qbrt_browser_js_audio_start__deps: ['$qbrtWeb', '$qbrtAudioNow'],
  qbrt_browser_js_audio_start: () => {
    var s = qbrtWeb, a = s.audio, starts = s.audioStarts;
    var now = starts[0].queue < 4 ? qbrtAudioNow() : a.currentTime;
    var idle = starts.filter((p) => p.at <= now).length;
    var soon = idle > 1 ? now + 0.01 + 2 * (a.baseLatency || 0) : starts[0].queue < 4 ? now : now + 0.0125;
    for (var p of starts) {
      var dry = p.at <= now;
      p.at = Math.round((dry ? soon : p.at) * a.sampleRate) / a.sampleRate;
      if (dry && p.queue === 4)
        s.audioFrom = p.at;
      s.audioLast[p.queue]?.stop(p.at);
      s.audioLast[p.queue] = p.node;
      p.node.start(p.at);
      s.audioEnds[p.queue] = p.at + p.buf.length / a.sampleRate;
      if (s.audioWaiting[p.queue])
        s.audioWaiting[p.queue].push(p);
    }
    s.audioStarts = [];
    s.audioEnd = Math.max(...s.audioEnds);
  },

  // The raw samples not played yet, without the time ahead of the first: never more than were queued.
  qbrt_browser_js_audio_queued__deps: ['$qbrtWeb'],
  qbrt_browser_js_audio_queued: () => {
    var s = qbrtWeb, a = s.audio;
    return Math.max(0, Math.round((s.audioEnds[4] - Math.max(a.currentTime, s.audioFrom)) * a.sampleRate));
  },

  // Emscripten's terminal hands output to Module.print a line at a time; this
  // hands over a partial line too (a prompt with no newline), after the C
  // side has flushed its stdio buffers.
  qbrt_browser_js_console_flush__deps: ['$FS', '$TTY'],
  qbrt_browser_js_console_flush: () => {
    for (var fd = 1; fd <= 2; fd++) {
      var s = FS.getStream(fd);
      if (s && s.tty && s.tty.output && s.tty.output.length && s.tty.ops.fsync)
        s.tty.ops.fsync(s.tty);
    }
  },

  // A program that prints without a line end: Emscripten's terminal would keep all of it. opts.moreText of
  // Module.qbrtStart gets the line in parts, each of whole characters (docs/adr/1842-*.md).
  $qbrtWebLongLines__deps: ['$TTY', '$UTF8ArrayToString'],
  $qbrtWebLongLines: (moreText) => {
    var write = TTY.stream_ops.write;
    TTY.stream_ops.write = (stream, ...rest) => {
      var n = write(stream, ...rest), tty = stream.tty, line = tty.output;
      if (tty.ops === TTY.default_tty_ops && line.length >= 4096) {
        var end = line.length;
        while (end > line.length - 4 && (line[end - 1] & 0xC0) === 0x80)
          end--;
        // the last character is cut off with what may be missing of it
        if (line[end - 1] >= 0xC0)
          end--;
        else
          end = line.length;
        moreText(UTF8ArrayToString(line, 0, end));
        tty.output = line.slice(end);
      }
      return n;
    };
  },

  // A line of console input (docs/adr/1830-*.md): opts.askLine of Module.qbrtStart, a function of the text
  // of the line that the program has begun, which gives a promise for the line that was typed. Without
  // that function every read is at the end of input. s.asked settles once there is something to read.
  qbrt_browser_js_line_ready__deps: ['$qbrtWeb', '$FS', '$UTF8ArrayToString'],
  qbrt_browser_js_line_ready: () => {
    var s = qbrtWeb;
    if (!s.askLine || s.line)
      return 1;
    if (!s.asked) {
      var out = FS.getStream(1), begun = out && out.tty && out.tty.output || [];
      s.asked = s.askLine(UTF8ArrayToString(begun, 0, begun.length)).then((text) => {
        s.line = new TextEncoder().encode(text + '\n');
        s.asked = null;
      });
    }
    return 0;
  },

  qbrt_browser_js_read_line__deps: ['$qbrtWeb'],
  qbrt_browser_js_read_line: (buf, cap) => {
    var s = qbrtWeb, line = s.line;
    if (!line)
      return -1;
    var n = Math.min(line.length, cap - 1);
    HEAPU8.set(line.subarray(0, n), buf);
    HEAPU8[buf + n] = 0;
    s.line = n < line.length ? line.subarray(n) : null;
    return n;
  },

  // SHELL (docs/adr/1711-*.md): opts.shell of Module.qbrtStart, a function of the command and of
  // whether the program goes on without waiting (SHELL _DONTWAIT). It gives the exit status, 0 to 255, or -1
  // for a command it does not have; or a promise for one. An exception is the status -1. If it has a property resized,
  // that is called when the program has been given another size for its window (docs/adr/1701-*.md).
  // Returns 0 without such a function.
  qbrt_browser_js_shell__deps: ['$qbrtWeb', '$UTF8ToString'],
  qbrt_browser_js_shell: (cmd, nowait) => {
    var s = qbrtWeb;
    if (!s.shell)
      return 0;
    var run = { status: null };
    var end = (status) => { run.status = status | 0; };
    var failed = (e) => { console.error('SHELL: ' + (e && e.message || e)); end(-1); };
    if (!nowait)
      s.shellStatus = run;
    try {
      var r = s.shell(UTF8ToString(cmd), !!nowait);
      if (r && r.then)
        r.then(end, failed);
      else
        end(r);
    } catch (e) {
      failed(e);
    }
    return 1;
  },

  // 1 and the status when the last command waited for has ended
  qbrt_browser_js_shell_status__deps: ['$qbrtWeb'],
  qbrt_browser_js_shell_status: (out) => {
    var run = qbrtWeb.shellStatus;
    if (run.status === null)
      return 0;
    HEAP32[out >> 2] = run.status;
    return 1;
  },

  // --- _MESSAGEBOX (docs/adr/1692-*.md), _INPUTBOX$ and _COLORCHOOSERDIALOG (docs/adr/1904-*.md) ---------------

  // Before every other listener of the program's, from its first box on. While one is open every key is the
  // box's, and what is left of a press that it had, the repeats and the release, is never the program's.
  // (page.js, which listens earlier still, leaves the same keys alone.)
  $qbrtWebBoxKeys__deps: ['$qbrtWeb'],
  $qbrtWebBoxKeys: (e) => {
    var s = qbrtWeb, box = s.box, press = e.type === 'keydown';
    if (!box && !s.boxKeys.has(e.code))
      return;
    if (box && press)
      s.boxKeys.add(e.code);
    else if (!press || !e.repeat)
      s.boxKeys.delete(e.code);
    if (!box && press && !e.repeat)
      return;
    e.stopImmediatePropagation();
    // the browser may copy a part of the text; its other keys (F5) would end the program
    var copies = (e.ctrlKey || e.metaKey) && e.code === 'KeyC';
    if (!(box && press && box.key(e)) && !copies)
      e.preventDefault();
  },

  // A box with the title and the text, C strings of the program's: they are only ever set as text. icon and
  // buttons are QBRT_ICON_* and QBRT_BUTTONS_*; chosen is the answer of the default button. Escape is the last
  // button, as in sdl2.c. ask is a field between the text and the buttons, OK and Cancel: 1 a text, 2 one that is
  // hidden, both with the C string initial in it, 3 a colour, 0xRRGGBB, and its text. Returns 0 when this browser has no such box.
  qbrt_browser_js_box__deps: ['$qbrtWeb', '$qbrtWebBoxKeys', '$qbrtWebPadsHold', '$qbrtWebGamepads', '$qbrtWebFullscreen', '$qbrtWebQueue'],
  qbrt_browser_js_box: (title, text, icon, buttons, chosen, ask, initial, colour) => {
    var s = qbrtWeb, el = document.createElement('dialog');
    if (!s.stage || !el.showModal)
      return 0;
    if (!s.boxKeys) {
      s.boxKeys = new Set();
      for (var type of ['keydown', 'keyup'])
        window.addEventListener(type, qbrtWebBoxKeys, true);
      document.addEventListener('fullscreenchange', () => {
        // a stage that has just filled the screen is over the box
        if (s.box && document.fullscreenElement)
          s.box.show();
      });
      var place = () => s.box && s.box.place();
      window.addEventListener('resize', place);
      if (window.visualViewport)
        ['resize', 'scroll'].forEach((type) => visualViewport.addEventListener(type, place));
      var style = document.createElement('style');
      style.textContent = `
.qbrt-box { box-sizing: border-box; scrollbar-width: thin; width: fit-content; min-width: min(18rem, calc(100% - 1rem)); max-width: min(38rem, calc(100% - 1rem));
  max-height: calc(var(--qbrt-box-see, 100%) - 1rem); margin: auto; padding: 0; overflow: auto; border: 1px solid #777; border-radius: 10px;
  background: #262626; color: #eee; color-scheme: dark; font: 16px/1.4 sans-serif; text-align: left; cursor: auto; -webkit-user-select: text; user-select: text; }
.qbrt-box[open] { display: flex; flex-direction: column; }
.qbrt-box::backdrop { background: rgba(0, 0, 0, 0.5); }
.qbrt-box-text { flex: 0 1 auto; min-height: 3rem; overflow: auto; overscroll-behavior: contain; padding: 1rem; display: grid;
  grid-template-columns: auto 1fr; gap: 0 0.8rem; outline: none; }
.qbrt-box-text > :not([role=img]) { grid-column: 2; margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; }
.qbrt-box-text > h2 { font: bold 17px/1.4 sans-serif; padding-bottom: 0.4rem; }
.qbrt-box-text > [role=img] { grid-row: 1 / span 2; width: 32px; height: 32px; border-radius: 50%; background: #2a6fb0; color: #fff;
  font: bold 22px/32px sans-serif; text-align: center; -webkit-user-select: none; user-select: none; }
.qbrt-box-buttons { flex: none; display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 0.6rem; padding: 0.7rem 1rem;
  border-top: 1px solid #444; }
.qbrt-box-buttons > button { min-width: 84px; min-height: 44px; padding: 0 1rem; border: 1px solid #777; border-radius: 8px;
  background: #3a3a3a; color: #eee; font: inherit; cursor: pointer; touch-action: manipulation; }
.qbrt-box-field { flex: none; display: flex; gap: 0.6rem; padding: 0 1rem 1rem; }
.qbrt-box-field > input { box-sizing: border-box; flex: 1; width: 0; min-width: 0; height: 44px; margin: 0; padding: 0 0.6rem; border: 1px solid #777;
  border-radius: 8px; background: #111; color: #eee; font: 16px/1.4 sans-serif; }
.qbrt-box-field > input::selection { background: #2a6fb0; color: #fff; }
.qbrt-box-field > input[type=color] { padding: 0.3rem; cursor: pointer; }
.qbrt-box-field > input[aria-invalid=true] { border-color: #f66; color: #f99; }
.qbrt-box-buttons > button:focus, .qbrt-box-field > input:focus { outline: 3px solid #6cf; outline-offset: 1px; }
.qbrt-box-small { max-width: calc(100% - 0.4rem); max-height: calc(var(--qbrt-box-see, 100%) - 0.4rem); }
.qbrt-box-small > .qbrt-box-text { padding: 0.5rem; gap: 0 0.5rem; }
.qbrt-box-small > .qbrt-box-field { padding: 0 0.5rem 0.5rem; }
.qbrt-box-small > .qbrt-box-buttons { padding: 0.4rem; gap: 0.5rem; }
.qbrt-box-small > .qbrt-box-buttons > button { min-width: 56px; padding: 0 0.5rem; }
.qbrt-box-low { font-size: 14px; }
.qbrt-box-low > .qbrt-box-text > h2 { font-size: 14px; padding-bottom: 0; }
.qbrt-box-low > .qbrt-box-text > [role=img] { width: 24px; height: 24px; font: bold 16px/24px sans-serif; }
.qbrt-box-low > .qbrt-box-field > input { height: 32px; }
.qbrt-box-low > .qbrt-box-buttons > button { min-height: 32px; }
`;
      document.head.appendChild(style);
    }
    var set = [[['OK', 1]], [['OK', 1], ['Cancel', 0]], [['Yes', 1], ['No', 0]], [['Yes', 1], ['No', 2], ['Cancel', 0]]][buttons];
    var [sign, kind, tint] = [['i', 'Information', ''], ['!', 'Warning', '#a86a00'], ['\u{D7}', 'Error', '#b02a2a'], ['?', 'Question', '']][icon];
    // (a carriage return is a line end too, as in the system's boxes; UTF8ToString takes a byte that is no UTF-8
    // for the beginning of a longer character)
    var plain = (ptr) => new TextDecoder('utf-8', { ignoreBOM: true }).decode(HEAPU8.slice(ptr, HEAPU8.indexOf(0, ptr))).replace(/\r\n?/g, '\n');
    var add = (parent, tag, content) => {
      var child = document.createElement(tag);
      child.textContent = content || '';
      return parent.appendChild(child);
    };
    el.className = 'qbrt-box';
    el.setAttribute('role', ask ? 'dialog' : 'alertdialog');
    var body = add(el, 'div'), row = ask ? add(el, 'div') : null, foot = add(el, 'div');
    // field has what the program gets; line is what one types in: the same, or for a colour its text beside it
    var field = row && add(row, 'input'), line = ask === 3 ? add(row, 'input') : field, fields = row ? Array.from(row.children) : [];
    body.className = 'qbrt-box-text';
    body.tabIndex = -1;
    foot.className = 'qbrt-box-buttons';
    var mark = add(body, 'span', sign);
    mark.setAttribute('role', 'img');
    mark.setAttribute('aria-label', kind);
    mark.style.background = tint;
    title = plain(title);
    el.setAttribute('aria-label', title || kind);
    if (title)
      add(body, 'h2', title);
    var words = add(body, 'p', plain(text));
    words.id = 'qbrt-box-words';
    el.setAttribute('aria-describedby', words.id);
    // what can have the focus: the fields and the buttons
    var all = fields.concat(set.map(([label]) => add(foot, 'button', label)));
    var first = field ? 0 : Math.max(0, set.findIndex(([, value]) => value === chosen)), last = all.length - 1;
    if (field) {
      row.className = 'qbrt-box-field';
      field.type = ['text', 'password', 'color'][ask - 1];
      field.setAttribute('aria-label', words.textContent || title || (ask === 3 ? 'Colour' : 'Text'));
      for (var [name, value] of [['autocomplete', ask === 2 ? 'new-password' : 'off'], ['autocapitalize', 'off'], ['autocorrect', 'off'], ['spellcheck', 'false'], ['enterkeyhint', 'done']])
        line.setAttribute(name, value);
      field.value = ask === 3 ? '#' + colour.toString(16).padStart(6, '0') : plain(initial).replace(/\n/g, ' ');
    }
    var given = field && field.value;
    // the colour typed as text goes to the field; false: it is none
    var typed = () => {
      var hex = /^\s*#?([0-9a-f]{6})\s*$/i.exec(line.value);
      if (hex)
        field.value = '#' + hex[1].toLowerCase();
      line.setAttribute('aria-invalid', !hex);
      return !!hex;
    };
    if (ask === 3) {
      line.setAttribute('aria-label', 'The colour as #rrggbb');
      line.value = given;
      line.addEventListener('input', typed);
      field.addEventListener('input', () => {
        line.value = field.value;
        typed();
      });
    }
    // a frame's program (tools/web-run/program.js) has a page around it, with a button that stops it
    var framed = window.parent !== window, entered = true;
    // a pointer's press counts when it began in this box, and not in its first moment: a finger that was on the
    // canvas, or the second tap of two, would answer what nobody has read
    var shown = Infinity, presses = new Set();
    el.addEventListener('pointerdown', (e) => {
      if (e.timeStamp - shown > 300)
        presses.add(e.pointerId);
      else
        presses.delete(e.pointerId);
    }, true);
    // a key's or a screen reader's click has no pointer; older browsers' clicks do not say which one
    var meant = (e) => (e.pointerType === undefined ? !e.detail : !e.pointerType) ||
                       (e.pointerId === undefined ? presses.size > 0 : presses.has(e.pointerId));
    // the keys pressed in this box: one that was down before it types nothing
    var mine = new Set();
    // whether a key is the text field's, to edit its text; the browser's others would end the program
    var edits = (e) => {
      if (e.isComposing || e.keyCode === 229)
        return true;
      var key = e.key || '', command = (e.ctrlKey || e.metaKey) && !e.getModifierState('AltGraph') && !(e.ctrlKey && e.altKey);
      if (e.repeat && !mine.has(e.code))
        return false;
      if (Array.from(key).length === 1)
        return !command || /^[acvxyz]$/i.test(key) || key.charCodeAt(0) > 127 && /^Key[ACVXYZ]$/.test(e.code);
      return /^(Dead|Process|Unidentified|Backspace|Delete)$/.test(key) || !e.altKey && /^(Home|End|ArrowLeft|ArrowRight|Insert)$/.test(key);
    };
    var pads = new Map();
    var box = {
      // Over the part of the page that can be seen: a phone's keyboard covers a part of it, and tells only the
      // visualViewport. Not in a page that a person has zoomed.
      place: () => {
        var vv = window.visualViewport, page = document.documentElement;
        var see = vv && Math.abs(vv.scale - 1) < 0.01 ? vv : { offsetLeft: 0, offsetTop: 0, width: page.clientWidth, height: page.clientHeight };
        el.style.inset = [see.offsetTop, page.clientWidth - see.offsetLeft - see.width, page.clientHeight - see.offsetTop - see.height, see.offsetLeft]
          .map((n) => Math.max(0, n) + 'px').join(' ');
        el.style.setProperty('--qbrt-box-see', see.height + 'px');
        el.classList.toggle('qbrt-box-low', see.height <= 260);
        el.classList.toggle('qbrt-box-small', see.height <= 260 || see.width <= 330);
        if (fields.includes(document.activeElement))
          document.activeElement.scrollIntoView({ block: 'nearest' });
      },
      show: () => {
        box.place();
        var at = all.indexOf(document.activeElement);
        if (el.open)
          el.close();
        // the page around has the focus: showModal would take it from there, but not for an inert box
        entered = !framed || document.hasFocus();
        el.inert = !entered;
        el.showModal();
        el.inert = false;
        if (entered)
          all[at < 0 ? first : at].focus();
      },
      // the focus has come to this page; Firefox gives it to the box itself, not to a button
      enter: () => setTimeout(() => {
        if (s.box === box && all.indexOf(document.activeElement) < 0)
          all[first].focus();
      }),
      // Standard gamepads: the d-pad or the left stick moves and scrolls, A is Enter and B Escape. What is down
      // when the box comes, or when the focus does, is not a press.
      pads: () => {
        if (s.blurred || s.hidden) {
          pads.clear();
          return;
        }
        for (var g of qbrtWebGamepads()) {
          if (g.mapping !== 'standard')
            continue;
          var was = pads.get(g.index), before = was || {};
          // (a stick that trembles in one place does not move twice)
          var is = (i, axis, sign, held) => !!(g.buttons[i] && g.buttons[i].pressed) || g.axes[axis] * sign > (held ? 0.3 : 0.5);
          var now = { yes: is(0), no: is(1), back: is(14, 0, -1, before.back), on: is(15, 0, 1, before.on) };
          pads.set(g.index, now);
          body.scrollTop += (is(13, 1, 1) - is(12, 1, -1)) * 6;
          if (!was)
            continue;
          var at = all.indexOf(document.activeElement);
          if (now.yes && !was.yes || now.no && !was.no) {
            answer(now.yes && !was.yes ? at < 0 ? first : at : last);
            return;
          }
          var step = now.on && !was.on ? 1 : now.back && !was.back ? last : 0;
          if (step)
            all[at < 0 ? first : (at + step) % all.length].focus();
        }
      },
      // the browser gives the focus back to what had it, but after a click on a button without the text
      // cursor, and keys would type nothing there
      close: () => {
        s.box = null;
        // (6 and 7 of a standard pad are its triggers: positions, as the sticks are)
        for (var g of qbrtWebGamepads())
          s.padMute.set(g.index, new Set(Array.from(g.buttons, (b, i) => b.pressed && !(g.mapping === 'standard' && (i === 6 || i === 7)) ? i : -1)));
        el.close();
        el.remove();
        var at = document.activeElement;
        if (at && at.setSelectionRange)
          at.setSelectionRange(at.selectionStart, at.selectionEnd);
        qbrtWebPadsHold();
        qbrtWebFullscreen();
      },
      // true: the key is the browser's
      key: (e) => {
        var at = all.indexOf(document.activeElement), page = body.clientHeight * 0.9;
        if (!e.repeat)
          mine.add(e.code);
        var typing = at >= 0 && all[at] === line;
        if (typing && edits(e))
          return true;
        var by = { ArrowUp: -40, ArrowDown: 40, PageUp: -page, PageDown: page, Home: -body.scrollHeight, End: body.scrollHeight }[e.key];
        if (e.key === 'Enter' || e.key === ' ') {
          // a repeat is of a key that was down before the box came
          if (!e.repeat && ask === 3 && at === 0 && e.key === ' ')
            field.click(); // the browser's choice of colours
          else if (!e.repeat)
            answer(at < 0 ? first : at);
        } else if (e.key === 'Escape') {
          if (!e.repeat)
            answer(last);
        } else if (framed && at === 0 && e.key === 'Tab' && e.shiftKey) {
          // out of the box, to the Stop of the page around (tools/web-run/program.js). Any other page leaves it to
          // the browser's own order, which in Firefox keeps the focus in a modal element
          if (!Module['qbrtLeave'])
            return true;
          if (e.isTrusted && !e.repeat)
            Module['qbrtLeave']();
        } else if (e.key === 'Tab' || !typing && (e.key === 'ArrowLeft' || e.key === 'ArrowRight')) {
          var step = e.key === 'ArrowLeft' || e.key === 'Tab' && e.shiftKey ? last : 1;
          all[at < 0 ? first : (at + step) % all.length].focus();
        } else if (by) {
          body.scrollTop += by;
        }
        return false;
      },
    };
    var end = (value) => {
      if (s.box !== box)
        return;
      s.boxAnswer = value;
      s.boxText = value && field && (ask === 3 || field.value !== given) ? field.value : null;
      box.close();
    };
    // a field's Enter is OK, which waits for a colour if the text is none
    var answer = (i) => {
      var value = set[Math.max(0, i - fields.length)][1];
      if (value && ask === 3 && !typed()) {
        line.focus();
        line.select();
        return;
      }
      end(value);
    };
    all.forEach((b, i) => {
      if (fields.includes(b))
        return;
      b.type = 'button';
      b.addEventListener('click', (e) => meant(e) && answer(i));
    });
    if (field) {
      field.addEventListener('click', (e) => meant(e) || e.preventDefault());
      // Enter of a keyboard that gives no key for it
      line.addEventListener('beforeinput', (e) => {
        if (e.inputType === 'insertLineBreak') {
          e.preventDefault();
          answer(0);
        }
      });
      // Not the program's clipboard, which the window's listener would make it. A line break is a space in every
      // browser, as it is in qb64pe's answer.
      line.addEventListener('paste', (e) => {
        e.stopPropagation();
        var pasted = e.clipboardData ? e.clipboardData.getData('text/plain') : '';
        if (!/[\r\n]/.test(pasted))
          return;
        e.preventDefault();
        line.setRangeText(pasted.replace(/[\r\n]+$/, '').replace(/\r\n?|\n/g, ' '), line.selectionStart, line.selectionEnd, 'end');
        if (ask === 3)
          typed();
      });
      // The first focus selects the text, so typing replaces it. Not before: select() takes the focus, also from
      // the page around
      line.addEventListener('focus', () => line.select(), { once: true });
    }
    if (Module['qbrtLeave'])
      all[0].title = 'Shift+Tab leaves this box.';
    // the first focus that comes from the page around is the default button's
    el.addEventListener('focusin', () => {
      if (!entered) {
        entered = true;
        all[first].focus();
      }
    });
    // The browser closes the box, as at a phone's Back: no button, so cancelled
    el.addEventListener('cancel', (e) => {
      e.preventDefault();
      end(0);
    });
    el.addEventListener('close', () => el.open || end(0));
    s.stage.appendChild(el);
    s.box = box;
    // the program holds nothing while it waits
    qbrtWebPadsHold();
    s.letGo();
    for (var code of s.keys.held()) {
      s.boxKeys.add(code);
      for (var k of s.keys.event({ type: 'keyup', code }))
        qbrtWebQueue(1, k[0], k[1], k[2], 0, 0);
    }
    box.show();
    // the second of two frames begins after the first has shown it, which takes its time for a long text
    requestAnimationFrame(() => requestAnimationFrame(() => { shown = performance.now(); }));
    return 1;
  },

  // the answer of the last box, -1 while it is open
  qbrt_browser_js_box_answer__deps: ['$qbrtWeb'],
  qbrt_browser_js_box_answer: () => {
    if (qbrtWeb.box)
      qbrtWeb.box.pads();
    return qbrtWeb.box ? -1 : qbrtWeb.boxAnswer;
  },

  // What the field of the last box had at OK, for the program alone: a text, or a colour as #rrggbb. 0: the text
  // that the program gave, which nobody has changed.
  qbrt_browser_js_box_text__deps: ['$qbrtWeb', '$stringToNewUTF8'],
  qbrt_browser_js_box_text: () => {
    var text = qbrtWeb.boxText;
    qbrtWeb.boxText = null;
    return text === null ? 0 : stringToNewUTF8(text);
  },

  // Every program links this call, so it carries what the page uses:
  // Module.qbrtStart (the host loop, below), Module.qbrtState() (this file's
  // state), Module.qbrtResizeAgain() (the last size of the window once more), Module.qbrtFS (the program's file system, where the tests
  // look for the files input cases make and make one the program waits for) and Module.qbrtStorageIdle() (no
  // write-back of the kept directories pending).
  qbrt_browser_js_shutdown__deps: ['$qbrtWeb', '$qbrtWebStart', '$qbrtWebStorageIdle', '$qbrtWebResizeAgain', '$FS'],
  qbrt_browser_js_shutdown__postset: `
    Module['qbrtStart'] = (opts) => qbrtWebStart(opts);
    Module['qbrtState'] = () => qbrtWeb;
    Module['qbrtResizeAgain'] = () => qbrtWebResizeAgain();
    Module['qbrtFS'] = { analyzePath: (p) => FS.analyzePath(p), writeFile: (p, d) => FS.writeFile(p, d) };
    Module['qbrtStorageIdle'] = () => qbrtWebStorageIdle();
  `,
  qbrt_browser_js_shutdown: () => {
    if (qbrtWeb.box)
      qbrtWeb.box.close();
    if (qbrtWeb.audio)
      qbrtWeb.audio.close().catch(() => {});
    qbrtWeb.audio = null;
  },

  // --- files kept across visits (docs/adr/1067-*.md) --------------------------

  // Each directory in dirs becomes an IDBFS mount filled from IndexedDB
  // before the program starts. With autoPersist, IDBFS asks for a write-back
  // after a file written to is closed and after a file or directory is made,
  // removed or renamed ($qbrtWebWriteBack answers). All of them are in one
  // database, by path; it is named after key (the page's directory), so pages
  // under different paths of one origin (GitHub Pages: main's page and each
  // preview) keep their own files. Without IndexedDB, or when it refuses, the
  // directories stay in memory and the program runs the same.
  $qbrtWebStorage__deps: ['$qbrtWeb', '$FS', '$IDBFS', '$qbrtWebTruncates', '$qbrtWebWriteBack', '$qbrtWebStored', '$qbrtWebAbout'],
  $qbrtWebStorage: async (dirs, key) => {
    var st = qbrtWeb.storage = { state: 'none', dirs: [], error: '', roots: [], db: null, busy: false, again: false, copies: [], older: false,
      // of this page: its name, how many versions it has made, and what it knows of the store ($qbrtWebStore)
      page: Math.random().toString(36).slice(2) + Math.random().toString(36).slice(2), count: 0, known: new Map(), lines: new Map() };
    if (!dirs.length)
      return;
    var roots = [];
    try {
      if (typeof indexedDB === 'undefined')
        throw new Error('this page has no IndexedDB');
      IDBFS.queuePersist = qbrtWebWriteBack;
      for (var d of dirs) {
        FS.mkdirTree(d);
        var root = FS.mount(IDBFS, { autoPersist: true }, d);
        roots.push(root);
        qbrtWebTruncates(root.node_ops);
      }
      var [db, files] = await qbrtWebStored('qbooster:' + key + ':', dirs);
      // by path: a directory before what is in it
      for (var p of [...files.keys()].sort())
        if (dirs.some((d) => p.startsWith(d + '/'))) {
          IDBFS.storeLocalEntry(p, files.get(p), (err) => {
            if (err)
              throw err;
          });
          FS.lookupPath(p).node.qbrtStored = p;
          var { timestamp, contents } = files.get(p), time = timestamp.getTime();
          st.known.set(p, { time, mark: qbrtWebAbout(files.get('versions:'), p, time).mark, folder: !contents });
        }
    } catch (e) {
      for (var r of roots)
        FS.unmount(r.mount.mountpoint);
      st.state = 'unavailable';
      // Emscripten's file errors have a number and no message
      st.error = e.message || e.name + ' ' + e.errno;
      console.error('no files are kept: ' + st.error);
      return;
    }
    st.state = 'persistent';
    st.dirs = dirs.slice();
    st.roots = roots;
    st.db = db;
  },

  // A transaction on a database of files: work(store) makes the requests and
  // returns a promise. All of it is stored, or, when a request or anything
  // else in work fails, nothing.
  $qbrtWebTransaction: (db, mode, work) => new Promise((res, rej) => {
    var tx = db.transaction('FILE_DATA', mode), result, reason;
    tx.oncomplete = () => res(result);
    tx.onabort = () => rej(tx.error || reason || new Error('the transaction was aborted'));
    work(tx.objectStore('FILE_DATA')).then((value) => {
      result = value;
    }, (e) => {
      reason = e;
      try {
        tx.abort();
      } catch (e2) {
        // it has aborted already
      }
    });
  }),

  $qbrtWebRequest: (req) => new Promise((res, rej) => {
    req.onsuccess = () => res(req.result);
    req.onerror = (e) => rej(e.target.error);
  }),

  // The time of each stored file and directory, a Map by path.
  $qbrtWebTimes: (store) => new Promise((res, rej) => {
    var times = new Map(), req = store.index('timestamp').openKeyCursor();
    req.onerror = () => rej(req.error);
    req.onsuccess = () => {
      var c = req.result;
      if (!c)
        return res(times);
      times.set(c.primaryKey, c.key.getTime());
      c.continue();
    };
  }),

  // Opens the database of the kept directories and returns it with its files,
  // a Map from path to entry. Until #741 each directory had a database of its
  // own, named after its mount point: files in one are first copied to the
  // common database, in one transaction, and removed from the old one when that
  // has completed. Of two files of one name the later one is kept.
  // Another tab can do the same at any moment between two transactions. So the
  // copy compares within its own transaction; what has been copied before, by
  // any tab, is noted there with its time and not copied again, since the
  // program may have changed or removed it; and the files are read last.
  $qbrtWebStored__deps: ['$qbrtWebTransaction', '$qbrtWebRequest', '$qbrtWebTimes', '$PATH'],
  $qbrtWebStored: async (prefix, dirs) => {
    // null for an old database that does not exist: it is not made
    var open = (name, make) => new Promise((res, rej) => {
      var req = indexedDB.open(name);
      req.onupgradeneeded = () => {
        if (make)
          req.result.createObjectStore('FILE_DATA').createIndex('timestamp', 'timestamp');
        else
          req.transaction.abort();
      };
      req.onsuccess = () => res(req.result);
      req.onerror = (e) => {
        var err = e.target.error;
        !make && err.name === 'AbortError' ? res(null) : rej(err);
      };
    });
    var read = async (store) => {
      var [paths, entries] = await Promise.all([store.getAllKeys(), store.getAll()].map(qbrtWebRequest));
      return new Map(paths.map((p, i) => [p, entries[i]]));
    };
    var db = await open(prefix + 'files', true);
    for (let d of dirs) {
      let old = await open(prefix + d);
      if (!old)
        continue;
      let found = await qbrtWebTransaction(old, 'readonly', read), done = new Map();
      if (found.size)
        await qbrtWebTransaction(db, 'readwrite', async (store) => {
          // no path begins like this name, and with no time it is in no index
          var note = 'moved:' + d, files = await read(store), moved = files.get(note) || new Map(), asked = [];
          for (var [p, entry] of found) {
            var time = entry.timestamp.getTime();
            if (moved.get(p) !== time) {
              var up = PATH.dirname(p), dir = files.get(up), now = files.get(p);
              // what would replace a directory by a file or the other way
              // round, or has no directory to be in, stays in the old database
              if (up !== d && (!dir || dir.contents) || now && !now.contents !== !entry.contents)
                continue;
              if (!now || now.timestamp < entry.timestamp) {
                files.set(p, entry);
                asked.push(store.put(entry, p));
              }
              // not a directory: a file saved in it later needs it
              if (entry.contents)
                moved.set(p, time);
            }
            done.set(p, time);
          }
          if (done.size)
            asked.push(store.put(moved, note));
          await Promise.all(asked.map(qbrtWebRequest));
        });
      if (done.size)
        await qbrtWebTransaction(old, 'readwrite', async (store) => {
          // not what an earlier version of the page has saved since
          var times = await qbrtWebTimes(store);
          await Promise.all([...done.keys()].filter((p) => times.get(p) === done.get(p)).map((p) => qbrtWebRequest(store.delete(p))));
        });
      old.close();
    }
    return [db, await qbrtWebTransaction(db, 'readonly', read)];
  },

  // Asks for a write-back of the kept directories, in the next turn of the
  // event loop: between the host's steps, when the program is stopped at a
  // yield. Filling them asks for it too (IDBFS makes the files as a program
  // does): there is none before every directory is filled, and never one after
  // a failure to fill them, which would store the emptiness.
  $qbrtWebWriteBack__deps: ['$qbrtWeb', '$qbrtWebStore'],
  $qbrtWebWriteBack: () => {
    var st = qbrtWeb.storage;
    if (st.state !== 'persistent')
      return;
    st.again = true;
    if (st.busy)
      return;
    st.busy = true;
    setTimeout(async () => {
      while (st.again) {
        st.again = false;
        var error = '';
        try {
          await qbrtWebStore(st);
        } catch (e) {
          error = 'the files are not stored: ' + (e.message || e);
        }
        if (error && error !== st.error)
          console.error(error);
        st.error = error;
      }
      st.busy = false;
    }, 0);
  },

  // What the note 'versions:' says of the stored version of a file with this
  // time: { mark, line, folder, of }. The note is a Map by path that each page
  // writes with what it stores; a page made before #900 does not, and then the
  // note is of an earlier version, with another time, and says nothing.
  $qbrtWebAbout: (note, p, time) => {
    var n = note && note.get(p);
    return n && n.time === time ? n : { mark: '' };
  },

  // One write-back, in one transaction, which also compares: so two tabs that
  // store at once do it one after the other. The page stores and removes only
  // what it has changed itself since it loaded or stored it (st.known), and
  // after a failure all is as it was. So no file the program still has is ever
  // without a stored copy, whatever NAME, KILL and writes come between two
  // write-backs, and what another tab has stored stays (docs/adr/1067-*.md):
  // a file that this page has deleted and another has changed since is not
  // removed, and one that both have changed is kept beside this page's as a copy.
  // A tab with a page made before #900 stores and removes without all this:
  // what it did to a file that this page has stored is put right here.
  $qbrtWebStore__deps: ['$FS', '$IDBFS', '$PATH', '$qbrtWeb', '$qbrtWebTransaction', '$qbrtWebRequest', '$qbrtWebTimes', '$qbrtWebAbout'],
  $qbrtWebStore: async (st) => {
    var sent = new Map(), known, lines, copies, older;
    await qbrtWebTransaction(st.db, 'readwrite', async (store) => {
      var [times, note] = await Promise.all([qbrtWebTimes(store), qbrtWebRequest(store.get('versions:'))]);
      // from here to the last request of a file of this page nothing else runs: this is the moment
      st.again = false;
      note = note || new Map();
      known = new Map(st.known);
      // of each name that this page has stored: its line of versions, which a new file with the name goes on with
      lines = new Map(st.lines);
      copies = [];
      older = false;
      var asked = [], here = new Map(), changed = new Set(), forgotten = false;
      var ask = (req) => asked.push(qbrtWebRequest(req));
      var about = (p) => qbrtWebAbout(note, p, times.get(p));
      var same = (p) => times.get(p) === known.get(p).time && about(p).mark === known.get(p).mark;
      var below = (p) => [...times.keys()].filter((q) => q.startsWith(p + '/'));
      for (var r of st.roots)
        IDBFS.getLocalSet(r.mount, (err, set) => {
          if (err)
            throw err;
          for (var [p, { timestamp }] of set.entries) {
            var time = timestamp.getTime(), node = FS.lookupPath(p).node, k = known.get(p), n = note.get(p), from = known.get(node.qbrtStored);
            var lost = k && k.own && n && n.mark === k.mark && n.time === k.time && times.get(p) !== n.time;
            older = older || lost;
            // changed, or another file than the one stored under this name, which can have the same time
            if (!k || k.time !== time || node.qbrtStored !== p || lost)
              changed.add(p);
            // a file that was only moved is the version that it was
            here.set(p, { time, node, mark: from && from.time === time && from.mark || st.page + ':' + ++st.count });
            if (node.qbrtStored && node.qbrtStored !== p && lines.has(node.qbrtStored))
              lines.set(node.qbrtStored, { ...lines.get(node.qbrtStored), moved: true });
          }
        });
      var remove = (p) => {
        ask(store.delete(p));
        times.delete(p);
        note.delete(p);
      };

      // The copy that was made of a version of p in this line. It is an earlier state of what the line has now,
      // so it can give its name to another, unless anyone has changed it: then it is not in the note any more
      var copyOf = (p, line) => line && [...note.keys()].find((q) => about(q).of === p && about(q).line === line && !about(q).folder && !here.has(q));
      // whether a file that is no copy has this version when the write-back is done
      var stands = (mark) => mark && ([...changed].some((q) => here.get(q).mark === mark)
        || [...note.keys()].some((q) => about(q).mark === mark && !about(q).of && !changed.has(q)));
      var newName = (p) => {
        var file = PATH.basename(p), dot = file.lastIndexOf('.'), end = dot > 0 ? file.slice(dot) : '';
        // a name has 255 bytes at most; whole characters are cut
        var cut = (s, most) => {
          var all = Array.from(s);
          while (new TextEncoder().encode(all.join('')).length > most)
            all.pop();
          return all.join('');
        };
        end = cut(end, 200);
        for (var n = 1; ; n++) {
          var tail = '-copy' + n + end;
          var name = PATH.dirname(p) + '/' + cut(dot > 0 ? file.slice(0, dot) : file, 255 - new TextEncoder().encode(tail).length) + tail;
          if (!times.has(name) && !here.has(name))
            return name;
        }
      };
      // The stored version of p, a file or a folder with all that is in it, makes room for entry, of the line ours.
      // While two tabs take turns there is one copy
      var aside = (p, entry, ours) => {
        var theirs = about(p), mine = entry.contents && entry.contents.slice();
        if (theirs.folder && !mine)
          return;
        var inside = mine ? below(p) : [], one = copyOf(p, theirs.line), other = copyOf(p, ours), name = one || other || newName(p);
        for (let q of [p, ...inside]) {
          let to = name + q.slice(p.length), n = { ...about(q), time: times.get(q), of: q === p ? p : undefined };
          asked.push(qbrtWebRequest(store.get(q)).then((old) => {
            // two folders are one, and so are two files with the same in them
            if (q === p && (old.contents ? mine && old.contents.length === mine.length && old.contents.every((b, i) => b === mine[i]) : !mine))
              return;
            note.set(to, n);
            if (q === p) {
              copies.push({ file: p, copy: name });
              if (one && other) {
                note.delete(other);
                return Promise.all([store.put(old, to), store.delete(other)].map(qbrtWebRequest));
              }
            }
            return qbrtWebRequest(store.put(old, to));
          }));
          // the name is taken
          times.set(to, times.get(q));
          if (q !== p)
            remove(q);
        }
      };
      var keep = (p) => {
        if (sent.has(p))
          return;
        var { time, node, mark } = here.get(p), was = known.get(p), up = PATH.dirname(p), entry;
        sent.set(p, node);
        // the folder it is in, when another tab has removed it or put a file there
        if (!st.dirs.includes(up) && !(times.has(up) && known.has(up) && known.get(up).folder && same(up)))
          keep(up);
        IDBFS.loadLocalEntry(p, (err, e) => {
          if (err)
            throw err;
          entry = e;
        });
        var folder = !entry.contents, { line, moved } = lines.get(p) || {}, copy = copyOf(p, line);
        // the file that had the name is there under another: a copy of it is only given up when the text stands elsewhere
        if (!line || moved && copy && !stands(about(copy).mark))
          line = st.page + ':' + ++st.count;
        lines.set(p, { line });
        if (times.has(p) && (!was || !same(p) || was.folder && !folder && below(p).length))
          aside(p, entry, line);
        ask(store.put(entry, p));
        times.set(p, time);
        note.set(p, { time, mark, line, folder });
        known.set(p, { time, mark, folder, own: true });
      };

      // the innermost first
      for (var p of [...known.keys()].sort().reverse())
        if (!here.has(p)) {
          var k = known.get(p), n = note.get(p);
          if (times.has(p) && (k.folder ? (same(p) || about(p).folder) && !below(p).length : same(p)))
            remove(p);
          else if (n && n.mark === k.mark && n.time === k.time && !same(p))
            // a page made before #900 was first: the one that stored the file is not to put it back
            forgotten = note.delete(p);
          known.delete(p);
        }
      changed.forEach(keep);
      await Promise.all(asked);
      if (asked.length || forgotten)
        await qbrtWebRequest(store.put(note, 'versions:'));
    });
    st.known = known;
    st.lines = lines;
    for (var [p, node] of sent)
      node.qbrtStored = p;
    for (var c of copies)
      console.warn(`${c.file} was changed in another tab too: that version is now ${c.copy}`);
    st.copies.push(...copies);
    older = older && !st.older;
    if (older) {
      st.older = true;
      console.warn('another tab with an older version of this page is open, and replaces files that this one has stored');
    }
    if (copies.length || older)
      qbrtWeb.otherTabs?.(copies, older);
  },

  // IDBFS writes a file back after a write to it is followed by its close, and
  // only if its time has changed. Emptying a file (OPEN FOR OUTPUT, then
  // CLOSE) is no write to it and leaves its time (Emscripten 7.0.5): a change
  // of size through ops, a kept directory's node_ops, does both here.
  $qbrtWebTruncates: (ops) => {
    var setattr = ops.setattr;
    ops.setattr = (node, attr) => {
      setattr(node, attr);
      if (attr.size !== undefined) {
        node.mtime = node.ctime = Date.now();
        node.isModified = true;
      }
    };
  },

  // NAME between two directories that the page mounts separately, a kept one
  // and another: Emscripten's rename refuses it (EXDEV), but to the program
  // they are one disk. The file or folder is copied and the old one deleted,
  // with the results rename() has on one disk: 0 done, 1 no such file, 2 into
  // itself, 3 any other failure. Everything is read before anything changes.
  // A file that is open stays open, under its new name.
  qbrt_browser_js_move__deps: ['$FS', '$PATH_FS', '$UTF8ToString'],
  qbrt_browser_js_move: (fromPtr, toPtr) => {
    var from = PATH_FS.resolve(UTF8ToString(fromPtr)), to = PATH_FS.resolve(UTF8ToString(toPtr));
    var within = (p, dir) => (p + '/').startsWith(dir + '/');
    var stat = (p) => {
      try {
        return FS.lstat(p);
      } catch (e) {
        return null;
      }
    };
    var list = [];
    var read = (p, q) => {
      var s = FS.lstat(p), node = FS.lookupPath(p).node;
      if (FS.isDir(s.mode)) {
        list.push({ p, q, s });
        for (var name of FS.readdir(p))
          if (name !== '.' && name !== '..')
            read(p + '/' + name, q + '/' + name);
      } else if (FS.isFile(s.mode)) {
        list.push({ p, q, s, node, data: FS.readFile(p) });
      } else {
        throw new Error('neither a file nor a folder');
      }
    };
    var a = stat(from), b = stat(to);
    if (!a)
      return 1;
    if (within(to, from))
      return 2;
    for (var m of FS.getMounts(FS.root.mount))
      if (within(m.mountpoint, from))
        return 3;
    try {
      read(from, to);
      // refuses a new name of the other kind and a folder that is not empty
      if (b)
        FS.isDir(a.mode) ? FS.rmdir(to) : FS.unlink(to);
      for (var e of list) {
        if (e.node) {
          FS.writeFile(e.q, e.data, { canOwn: true });
          var node = FS.lookupPath(e.q).node;
          for (var st of FS.streams)
            if (st && st.node === e.node) {
              st.node = node;
              st.path = e.q;
              st.stream_ops = node.stream_ops;
            }
        } else {
          FS.mkdir(e.q);
        }
        FS.chmod(e.q, e.s.mode);
      }
      // the innermost first: a file made in a folder changes the folder's time
      for (var e2 of list.reverse()) {
        FS.utime(e2.q, e2.s.atime, e2.s.mtime);
        e2.node ? FS.unlink(e2.p) : FS.rmdir(e2.p);
      }
    } catch (err) {
      return 3;
    }
    return 0;
  },

  // true when no write-back is waiting or under way
  $qbrtWebStorageIdle__deps: ['$qbrtWeb'],
  $qbrtWebStorageIdle: () => {
    var st = qbrtWeb.storage;
    return !st || !st.busy;
  },

  // --- the page-hidden signal (docs/adr/1511-*.md) -----------------------------

  // While the page is hidden (visibilitychange to hidden, or pagehide) the
  // empty file /tmp/qbrt_hidden exists in the program's file system; it is
  // removed when the page is visible again (visibilitychange to visible,
  // pageshow). /tmp is made by Emscripten's file system and is never one of
  // the kept directories, so the file is not written back. The loop is woken
  // at each change (qbrtWeb.wake), so that a wait for an animation frame,
  // which a hidden page never gets, ends at once.
  $qbrtWebHidden__deps: ['$qbrtWeb', '$qbrtWebPadsHold', '$FS'],
  $qbrtWebHidden: () => {
    var s = qbrtWeb, path = '/tmp/qbrt_hidden';
    var set = (hidden) => {
      if (hidden === s.hidden)
        return;
      s.hidden = hidden;
      try {
        FS.mkdirTree('/tmp');
        if (hidden)
          FS.writeFile(path, '');
        else
          FS.unlink(path);
      } catch (e) {
        // the program removed it itself
      }
      qbrtWebPadsHold();
      if (s.wake)
        s.wake();
    };
    var now = () => document.visibilityState === 'hidden';
    document.addEventListener('visibilitychange', () => set(now()));
    window.addEventListener('pagehide', () => set(true));
    window.addEventListener('pageshow', () => set(now()));
    s.hidden = false;
    set(now());
  },

  // --- the host loop ---------------------------------------------------------

  // Module.qbrtStart({ stage, canvas, args, scale, audio, touch, touchKeys, pollBudgetNs, persist, storageKey,
  // startDir, shell, askLine, moreText, size, onFirstFrame, onEnd }): the page calls it from a user gesture, which allows the
  // AudioContext to start. args are the program's arguments after argv[0], which is
  // Module.qbrtProgram (the program's path in the file system: its directory
  // becomes the current one, as for a native program). touch is 'auto' (the
  // default), 'on' or 'off' (touch.js, Controls.start); touchKeys names the program's
  // controls, config.js's touch (keyboard.js, controls). persist lists the
  // directories kept across visits (default none), storageKey names their
  // databases ($qbrtWebStorage). startDir is the directory the program is
  // started from, its _STARTDIR$ (default the file system's current one, /). shell serves the
  // program's SHELL (qbrt_browser_js_shell; default none: SHELL has no effect), and
  // askLine its console input (qbrt_browser_js_line_ready; default none: a read is at the end of input).
  // size is the person's choice of the display size and its buttons (page.js; default none: a window).
  // moreText takes the parts of a long unfinished line ($qbrtWebLongLines; default none: Module.print gets it whole).
  $qbrtWebStart__deps: ['$qbrtWeb', '$qbrtAudioNow', '$qbrtWebLongLines', '$qbrtWebQueue', '$qbrtWebListen', '$qbrtWebLayout', '$qbrtWebStorage', '$qbrtWebHidden', '$stringToNewUTF8', '$FS', 'malloc',
    'qbrt_browser_start', 'qbrt_browser_step', 'qbrt_browser_wait_ms', 'qbrt_browser_exit_code'],
  $qbrtWebStart: async (opts) => {
    var s = qbrtWeb;
    s.stage = opts.stage;
    s.canvas = opts.canvas;
    s.scale = opts.scale > 0 ? opts.scale : 0;
    s.onFirstFrame = opts.onFirstFrame;
    s.shell = opts.shell || null;
    s.otherTabs = opts.otherTabs || null;
    s.askLine = opts.askLine || null;
    s.size = opts.size || null;
    if (s.size)
      s.size.place = () => qbrtWebLayout();
    if (opts.moreText)
      qbrtWebLongLines(opts.moreText);
    s.ctx = s.canvas.getContext('2d', { alpha: false });
    // a browser may drop a canvas's content, as of a page in the background, and give it back empty; Safari
    // has no contextrestored event, so a page that is visible again counts as such a one too
    var lost = () => { s.lost = true; };
    s.canvas.addEventListener('contextrestored', lost);
    document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') lost(); });
    window.addEventListener('pageshow', lost);
    s.canvas.style.position = 'absolute';
    s.canvas.style.visibility = 'hidden';
    if (opts.audio !== false) {
      var AC = window.AudioContext || window.webkitAudioContext;
      try {
        s.audio = AC ? new AC({ latencyHint: 'interactive' }) : null;
        if (s.audio)
          s.audio.resume();
      } catch (e) {
        s.audio = null;
      }
    }
    qbrtWebListen();
    // The controls of the program's config (opts.touchKeys): a pad, on-screen
    // keys, or, without any, the device's own keyboard. Keys are key events,
    // through the same State as the page's own.
    var use = qbrtKeyboard.controls(opts.touchKeys, qbrtKeys.usage);
    var typing = () => s.events.some((w) => w.turn);
    s.pace = new qbrtKeyboard.Pace();
    var emit = (e) => {
      // a key of the bar held while text goes out repeats once its turn has come
      if (e.repeat && typing())
        return;
      for (var k of s.keys.event(e))
        qbrtWebQueue(1, k[0], k[1], k[2], 0, 0);
    };
    var on = () => {
      s.stage.style.touchAction = 'none';
      qbrtWebLayout();
    };
    var own = null, pad = null;
    if (use.own === 'pad')
      own = new qbrtTouch.Controls(s.stage, pad = new qbrtTouch.Pad((ev) => s.padEvents.push(ev)), on);
    else if (use.own)
      own = new qbrtTouch.KeyControls(s.stage, new qbrtTouch.KeyPad(emit), use.own, on);
    if (pad) {
      // attached when the controls come on; its events go in the pad queue as a gamepad's do
      own.onEnable = () => {
        pad.attach(s.padIds++);
        on();
      };
    }
    s.touch = !use.keyboard ? own : new qbrtKeyboard.KeyboardControls(s.stage, s.canvas, {
      emit: emit,
      mark: (m) => s.events.push(m),
      quiet: () => (s.events.length ? 0 : performance.now() - s.given),
      caps: () => s.keys.caps,
      capitals: !!use.capitals,
      pasting: () => s.events.some((w) => w.until > 0),
      letGo: () => s.letGo(),
      place: () => qbrtWebLayout(),
    }, use.actions, own, on);
    s.touch.start(opts.touch || 'auto');
    // after the AudioContext, which must be made during the gesture
    await qbrtWebStorage(opts.persist || [], opts.storageKey || '');
    var prog = Module['qbrtProgram'] || '/app/program';
    // the program's directory, which it makes current: the data package may
    // not have made it
    FS.mkdirTree(prog.replace(/\/[^/]*$/, '') || '/');
    if (opts.startDir) {
      FS.mkdirTree(opts.startDir);
      FS.chdir(opts.startDir);
    }
    qbrtWebHidden();
    var argv = [prog].concat(opts.args || []);
    var ptrs = _malloc(4 * (argv.length + 1));
    argv.forEach((a, i) => { HEAPU32[(ptrs >> 2) + i] = stringToNewUTF8(a); });
    HEAPU32[(ptrs >> 2) + argv.length] = 0;
    var budget = opts.pollBudgetNs === undefined ? -1 : opts.pollBudgetNs;
    if (_qbrt_browser_start(argv.length, ptrs, budget) !== 0)
      throw new Error('cannot start the program');
    // a hidden page gets no animation frames: its frames are timers
    var frame = () => new Promise((res) => {
      var done = () => {
        if (s.wake === done)
          s.wake = null;
        res();
      };
      if (s.hidden) {
        setTimeout(done, 16);
      } else {
        s.wake = done;
        requestAnimationFrame(done);
      }
    });
    var later = (ms) => new Promise((res) => setTimeout(res, ms));
    var chan = new MessageChannel(), pending = [];
    chan.port1.onmessage = () => pending.shift()();
    var soon = () => new Promise((res) => { pending.push(res); chan.port2.postMessage(0); });
    for (;;) {
      if (s.audio)
        qbrtAudioNow();        // seen at the start of each step, before the program computes
      var kind = await _qbrt_browser_step();
      if (kind === 1) {          // QBRT_STEP_FRAME
        await frame();
      } else if (kind === 2) {   // QBRT_STEP_WAIT
        var ms = _qbrt_browser_wait_ms();
        s.waitStart = performance.now();
        // below 0, a wait for a line: asked is there once the program has looked for one
        await (ms > 0 ? later(ms) : ms < 0 && s.asked || soon());
      } else if (kind === 3) {   // QBRT_STEP_POLL
        await soon();
      } else {                   // QBRT_STEP_FINISHED
        s.finished = true;
        s.exitCode = _qbrt_browser_exit_code();
        if (s.touch.close)
          s.touch.close();
        if (opts.onEnd)
          opts.onEnd(s.exitCode);
        return s.exitCode;
      }
    }
  },

});
