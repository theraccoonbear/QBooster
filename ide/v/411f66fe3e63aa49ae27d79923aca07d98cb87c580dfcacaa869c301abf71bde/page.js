// Loads a program built for the browser (scripts/web-build.sh,
// docs/adr/1066-*.md) and starts it on the user's first click or key.
//
// Two builds of the program sit beside this file: jspi/ (JavaScript Promise
// Integration) and asyncify/ (for browsers without JSPI). The page loads the
// JSPI build when the browser has the current JSPI API, which V8 documents as
// WebAssembly.Suspending being defined, and the Asyncify build otherwise; the
// build's exports are promising, so WebAssembly.promising must be defined too.
// Page parameters:
//   ?wasm=jspi|asyncify   use that build whatever the browser has
//   ?args=A+B             the program's arguments instead of the build's; no effect with
//                         config.js's fixedArgs
//   ?console=1            keep the console text shown over the frames
//   ?scale=N              N page pixels per screen pixel in a window (1: the
//                         size a desktop window has), instead of the largest
//                         whole number that fits
//   ?touch=1|0            the touch controls on, or off; by default they come
//                         on for a phone or a tablet (a coarse pointer) and
//                         at the first touch elsewhere (docs/adr/1071-*.md): what
//                         config.js's touch names, a pad or on-screen keys, or
//                         the device's own keyboard (docs/adr/1779-*.md)
// window.qbrtPage reports what happens, for people and for tests;
// Module.qbrtState().storage whether the directories of config.js's persist
// are kept across visits (docs/adr/1067-*.md).
(function () {
  'use strict';
  var cfg = window.qbrtConfig || {};
  var params = new URLSearchParams(location.search);
  var jspi = typeof WebAssembly === 'object' && typeof WebAssembly.Suspending === 'function' &&
    typeof WebAssembly.promising === 'function';
  var forced = params.get('wasm');
  var mech = cfg.jspiOnly ? 'jspi' : forced === 'jspi' || forced === 'asyncify' ? forced : jspi ? 'jspi' : 'asyncify';
  var args = params.has('args') && !cfg.fixedArgs ? params.get('args').split(' ').filter(Boolean) : cfg.args || [];
  var keepConsole = params.get('console') === '1';
  var touch = params.get('touch') === '1' ? 'on' : params.get('touch') === '0' ? 'off' : 'auto';
  var coarse = window.matchMedia && matchMedia('(pointer: coarse)').matches;

  var stage = document.getElementById('stage');
  var canvas = document.getElementById('canvas');
  var overlay = document.getElementById('overlay');
  var message = document.getElementById('message');
  var con = document.getElementById('console');
  document.getElementById('mech').textContent = mech;
  if (cfg.title)
    document.title = cfg.title;
  // credits.html beside the page: a third-party program's credit and licence (scripts/web-app.sh)
  if (cfg.credits)
    document.getElementById('credits').hidden = false;

  var page = window.qbrtPage = {
    mechanism: mech, jspiDetected: jspi, phase: 'loading', exitCode: null,
    errors: '', frames: () => 0,
  };

  // The program's output, whole, for people and tests. Of a program that prints without end it would fill the
  // memory, so past a limit there is none: what reads it then fails, and cannot take a part for the whole.
  var said = [], piece = [], size = 0;
  function record(text) {
    size += text.length;
    if (size > 16e6) {
      said = piece = null;
      record = function () {};
      return;
    }
    piece.push(text);
    if (piece.length === 4096) {
      said.push(piece.join(''));
      piece = [];
    }
  }
  Object.defineProperty(page, 'output', { enumerable: true, get: function () {
    if (!said)
      throw new Error('The program has printed more than 16 million characters: its output is not kept');
    return said.join('') + piece.join('');
  } });

  function say(text) {
    message.textContent = text;
    overlay.hidden = false;
  }

  function fail(text) {
    hideField();
    page.phase = 'error';
    page.errors += text + '\n';
    say(text);
  }

  // The console: the program's text, and behind it, while a line of input is wanted, a field for it
  // (docs/adr/1830-*.md).
  var typed = con.appendChild(document.createElement('span')).appendChild(document.createTextNode(''));
  var rows = 0;      // about how many lines of 80 characters it has
  var blocks = [];   // the same for each block of text above it
  var above = 0;     // and for all of them
  // how many are kept: a phone's browser may end a page that takes much memory (docs/adr/1842-*.md)
  var keep = coarse ? 20000 : 100000;
  var begun = '';    // what is shown of a line that the program has not finished
  var field = document.createElement('input');
  var lines = [];    // typed and not yet read
  var give = null;   // hands a line to the program that waits for one
  var leave = 0;     // the timer that ends the field in a program with a window
  var down = {};     // keys pressed for the field, whose repeats and release are not for the program either
  var atEnd = true;  // the end of the text is in sight; false once a person has scrolled up

  // Text goes into a small piece at the end. A full one becomes a block, which the browser need not lay out again
  // for every line and key that follow (docs/adr/1842-*.md). It draws a block whole, so none is large. A line that
  // the program has not finished stays out of it, except one of more than 8192 characters, which goes on in the
  // next one.
  function show(text) {
    typed.appendData(text);
    rows += Math.ceil(text.length / 80);
    if (text.endsWith('\n')) {
      if (rows >= 128 || typed.length > 8192)
        block(typed.length);
    } else if (typed.length > 8192) {
      block(typed.data.lastIndexOf('\n') + 1);
      if (typed.length > 8192)
        block(typed.length);
    }
    if (keepConsole || !page.frames())
      con.hidden = false;
  }

  // the first count characters of the piece become a block
  function block(count) {
    if (!count)
      return;
    var div = document.createElement('div'), last = typed.parentNode, rest = typed.data.slice(count);
    var left = Math.ceil(rest.length / 80);
    typed.deleteData(count, rest.length);
    con.insertBefore(div, last).appendChild(last);
    last = document.createElement('span');
    typed = last.appendChild(document.createTextNode(rest));
    div.after(last);
    blocks.push(rows - left);
    above += rows - left;
    rows = left;
    if (above > keep * 1.1)
      cut();
  }

  // The oldest text goes, many blocks at once because all below them is drawn again. What a person looks at stays
  // where it is.
  function cut() {
    var top = con.scrollTop, height = con.scrollHeight, note = con.querySelector('p');
    if (!note) {
      note = document.createElement('p');
      note.textContent = 'Only the end of the text is kept here: about ' + keep / 1000 + ',000 lines, or fewer long ones.';
      con.prepend(note);
    }
    while (above > keep) {
      above -= blocks.shift();
      note.nextSibling.remove();
    }
    con.scrollTop = top + con.scrollHeight - height;
  }

  function write(text) {
    record(text + '\n');
    show(text + '\n');
  }

  function print(text) {
    var rest = text.slice(begun.length);
    begun = '';
    record(text + '\n');
    show(rest + '\n');
  }

  // Module.qbrtStart's moreText: the first part of a long line that the program has not finished
  function more(text) {
    var rest = text.slice(begun.length);
    begun = '';
    record(text);
    show(rest);
  }

  Object.entries({ type: 'text', autocapitalize: 'off', autocorrect: 'off', autocomplete: 'off', spellcheck: 'false',
    enterkeyhint: 'enter', 'aria-label': 'A line of input for the program', placeholder: coarse ? 'Tap to type' : '',
    // the description that a screen reader gives, too
    title: 'Tab types a tab. Shift+Tab leaves the line.' })
    .forEach(function (a) { field.setAttribute(a[0], a[1]); });

  // shown once Tab has typed a tab into the line, until the line is done; outside the console, whose text a person may copy
  var way = document.createElement('div');
  way.id = 'way';
  way.textContent = 'Shift+Tab leaves this line';
  way.setAttribute('aria-hidden', 'true');     // the field's title says it

  // Module.qbrtStart's askLine
  function askLine(text) {
    show(text.slice(begun.length));
    begun = text;
    return new Promise(function (done) {
      give = done;
      next();
    });
  }

  page.asks = function () { return give !== null; };

  function next() {
    if (give && lines.length) {
      var done = give;
      give = null;
      field.classList.add('idle');
      // on a phone it stays for a moment: with it goes the keyboard, and the program may ask again at once
      if (page.frames() && coarse)
        leave = setTimeout(hideField, 100);
      else if (page.frames())
        hideField();
      done(lines.shift());
    } else if (give) {
      clearTimeout(leave);
      field.classList.remove('idle');
      if (!field.parentNode) {
        con.appendChild(field);
        stage.classList.add('asking');
        con.hidden = false;
        if (!coarse)
          field.focus({ preventScroll: true });
      }
      toEnd();
    }
  }

  function hideField() {
    clearTimeout(leave);
    give = null;
    if (!field.parentNode)
      return;
    field.remove();
    way.remove();
    stage.classList.remove('asking');
    con.style.top = con.style.bottom = '';
    con.hidden = page.frames() > 0 && !keepConsole;
  }

  // The console is what can be seen of the stage: a phone's keyboard covers a part of the page and tells
  // only the visualViewport
  function fit() {
    if (!field.parentNode)
      return;
    var vv = window.visualViewport, r = stage.getBoundingClientRect();
    if (vv && Math.abs(vv.scale - 1) < 0.01) {
      con.style.top = Math.max(0, vv.offsetTop - r.top) + 'px';
      con.style.bottom = Math.max(0, r.bottom - vv.offsetTop - vv.height) + 'px';
    }
    if (atEnd)
      con.scrollTop = con.scrollHeight;
  }

  // the field as wide as its text, and in sight
  function toEnd() {
    atEnd = true;
    fit();
    field.style.width = '0';
    field.style.width = field.scrollWidth + 2 + 'px';
    con.scrollTop = con.scrollHeight;
  }

  // the field's text is a whole line now
  function enter() {
    var line = field.value;
    field.value = '';
    way.remove();
    lines.push(line);
    show(line + '\n');
    next();
  }

  function insert(text) {
    field.setRangeText(text, field.selectionStart, field.selectionEnd, 'end');
  }

  // the text that scrolls (Firefox stops at it) or a link has the focus
  function elsewhere() {
    var at = document.activeElement;
    return at === con || !!at && at !== field && at.tabIndex >= 0;
  }

  // Whether a key press is a message box's of the program (browser.js, $qbrtWebBoxKeys).
  function boxed(e) {
    var s = page.phase === 'running' && Module.qbrtState();
    if (!s || !s.boxKeys || s.box)
      return s && s.box;
    if (!e.repeat)
      s.boxKeys.delete(e.code);
    return s.boxKeys.has(e.code);
  }

  // Before the browser's own listeners and the program's (browser.js): while the field is there, the keys
  // are its. A key stays with the one it was pressed for until its release. Before the first question of a program without a window they are the program's too, and what
  // they type is kept, as a terminal keeps it. Shift+Tab is the browser's, to leave the field by, and on another
  // control of the page Tab, Enter and Space are that one's.
  function keys(e) {
    var on = field.parentNode, mine = down[e.code];
    if (e.type === 'keyup') {
      if (mine) {
        delete down[e.code];
        e.stopImmediatePropagation();
      }
      return;
    }
    if (boxed(e))
      return;
    if (e.repeat && (on ? !mine && page.frames() : mine)) {
      e.preventDefault();
      e.stopImmediatePropagation();
      return;
    }
    // of a press before this one the release was lost, as with Alt+Tab
    if (!on)
      delete down[e.code];
    if (!on && (page.phase !== 'running' || page.frames()))
      return;
    var key = e.key || '', composed = e.isComposing || e.keyCode === 229;
    var plain = !e.ctrlKey && !e.altKey && !e.metaKey || e.getModifierState('AltGraph'), char = plain && Array.from(key).length === 1;
    if (on) {
      if (!e.repeat)
        down[e.code] = true;
      e.stopImmediatePropagation();
      if (plain && (key === 'Tab' && e.shiftKey || /^(Tab|Enter| )$/.test(key) && elsewhere()))
        return;
      if (document.activeElement !== field && (char || key === 'Backspace' || key === 'Enter'))
        field.focus({ preventScroll: true });
    } else if (char) {
      field.value += key;
    } else if (key === 'Backspace') {
      field.value = Array.from(field.value).slice(0, -1).join('');
    }
    if (composed)
      return;
    if (key === 'Enter' && plain) {
      e.preventDefault();
      enter();
    } else if (key === 'Tab' && plain && !e.shiftKey) {
      e.preventDefault();
      insert('\t');
      if (on)
        toEnd();
      if (give && !coarse)
        stage.appendChild(way);
    } else if (on && (/^F\d+$/.test(key) || key === 'Escape')) {
      e.preventDefault();
    }
  }
  window.addEventListener('keydown', keys, true);
  window.addEventListener('keyup', keys, true);
  field.addEventListener('input', toEnd);
  field.addEventListener('focus', function () {
    toEnd();
    // a browser selects all of the text when Tab comes to it, and the next key would replace it
    setTimeout(function () {
      if (field.value && field.selectionStart === 0 && field.selectionEnd === field.value.length)
        field.setSelectionRange(field.value.length, field.value.length);
    });
  });
  con.addEventListener('scroll', function () { atEnd = con.scrollHeight - con.scrollTop - con.clientHeight < 8; });
  // Enter of a keyboard that gives no key for it
  field.addEventListener('beforeinput', function (e) {
    if (e.inputType === 'insertLineBreak') {
      e.preventDefault();
      enter();
    }
  });
  field.addEventListener('paste', function (e) {
    var parts = e.clipboardData ? e.clipboardData.getData('text/plain').split(/\r\n|\r|\n/) : [];
    if (parts.length < 2)
      return;
    e.preventDefault();
    parts.forEach(function (part, i) {
      insert(part);
      if (i < parts.length - 1)
        enter();
    });
    toEnd();
  });
  // a tap anywhere on the text, unless it selects some; again when the phone's keyboard was closed
  con.addEventListener('click', function (e) {
    if (!field.parentNode || e.target === field || String(getSelection()))
      return;
    field.blur();
    field.focus({ preventScroll: true });
  });
  window.addEventListener('resize', fit);
  if (window.visualViewport)
    ['resize', 'scroll'].forEach(function (type) { visualViewport.addEventListener(type, fit); });

  // --- the display size (docs/adr/1959-*.md) ---
  //
  // Two buttons, one that fills the window with the program's screen and one for full screen; neither: the size of
  // ADR-1066. Full screen is the whole page's, so that all that belongs to it stays there: the buttons, and of the
  // IDE's page the program that runs. browser.js asks filled() and finds the place of the buttons. The page of the IDE
  // has them in a place of its own (tools/web-ide/panel.mjs). config.js's filled, true or false, is what the page
  // around a frame says (tools/web-run/program.js): there are no buttons then.
  // Shift+F6 goes to the buttons, Escape and a press of one back to the program.
  // Where they have to lie over the screen they are faint, and a press there is the program's, until the mouse or a
  // finger moves or they get the focus: they are clear then for 3 seconds, and take a press after the first 0.3.
  var display = page.display = (function () {
    var framed = cfg.filled !== undefined, root = document.documentElement, key = 'qbooster:size:' + storageKey();
    var view = false, unit = coarse ? 40 : 32, down = '', over = false, held = false, soon = 0, later = 0;
    var finger = touch === 'on' || touch === 'auto' && coarse, own = false, above = null;
    var el = document.createElement('div');
    el.id = 'size';
    el.className = 'qbrt-size';
    el.setAttribute('role', 'group');
    el.setAttribute('aria-label', 'Display size');

    function button(name, more, path, act) {
      var b = el.appendChild(document.createElement('button'));
      b.type = 'button';
      b.setAttribute('aria-label', name);
      b.title = name + more + '. Shift+F6 goes to these buttons, Escape back.';
      b.setAttribute('aria-keyshortcuts', 'Shift+F6');
      b.innerHTML = '<svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.6"><path d="' + path + '"/></svg>';
      b.addEventListener('click', function () {
        act();
        back();
      });
      return b;
    }
    var fill = button('Fill the window', '', 'M1.5 2.5h13v11h-13zM5 8h6M6.5 6L4.5 8l2 2M9.5 6l2 2-2 2', function () {
      var was = whole();
      view = was || !view;
      keep();
      if (was)
        document.exitFullscreen().catch(function () {});
      changed();
    });
    var full = button('Full screen', coarse ? '' : ': hold Escape to leave it', 'M2 6V2h4M10 2h4v4M14 10v4h-4M6 14H2v-4', function () {
      if (whole())
        document.exitFullscreen().catch(function () {});
      else
        // Escape stays the program's where the browser can do that (Firefox by this option, Chromium by lock() below):
        // holding it leaves full screen. A phone has no such key
        enter(coarse ? { navigationUI: 'hide' } : { navigationUI: 'hide', keyboardLock: 'browser' });
    });

    // the page has the full screen, and not the program by its own _FULLSCREEN
    function whole() {
      return document.fullscreenElement === root;
    }

    function enter(options) {
      Promise.resolve(root.requestFullscreen(options)).then(function () {
        if (navigator.keyboard && navigator.keyboard.lock)
          navigator.keyboard.lock(['Escape']).catch(function () {});
      }, function (e) {
        if (options.keyboardLock && e && e.name === 'NotSupportedError')
          enter({ navigationUI: 'hide' });
      });
    }

    // storage can be blocked, or full: the choice is then good until the page is left
    function keep() {
      try {
        if (view)
          localStorage.setItem(key, 'view');
        else
          localStorage.removeItem(key);
      } catch (e) {}
    }

    function changed() {
      fill.setAttribute('aria-pressed', view && !whole());
      full.setAttribute('aria-pressed', whole());
      if (api.place)
        api.place();
      if (api.onchange)
        api.onchange();
    }

    // the keyboard is the program's again
    function back() {
      if (el.contains(document.activeElement))
        document.activeElement.blur();
      if (api.back)
        api.back();
    }

    function wake(e) {
      if (e && e.type !== 'pointermove')
        held = e.type === 'pointerdown';
      if (!over)
        return;
      el.classList.add('awake');
      clearTimeout(later);
      later = setTimeout(function rest() {
        // the mouse is on them; a finger is not, whatever :hover says
        if (e && e.pointerType === 'mouse' && el.matches(':hover'))
          later = setTimeout(rest, 3000);
        else
          el.classList.remove('awake', 'ready');
      }, 3000);
      if (held) {
        // the press that woke them stays the program's to its end
        clearTimeout(soon);
        soon = 0;
      } else if (!soon) {
        soon = setTimeout(function () { soon = 0; el.classList.add('ready'); }, 300);
      }
    }

    var api = {
      element: framed ? null : el,
      filled: function () { return framed ? cfg.filled : view || whole(); },
      whole: whole,
      changed: changed,
      // What browser.js needs for the buttons in the stage: their length and height in a row, or null. idle: the screen
      // fills its part of the window without the first one; controls: it has touch controls, as every other program here then
      room: function (idle, controls) {
        own = idle;
        finger = controls;
        var count = show();
        return framed || !count || el.parentNode !== stage ? null : { long: count * unit, short: unit };
      },
      // The same strip at all times, for a program whose window can change its size (docs/adr/1701-*.md): what it is told
      // must not go by where its screen is
      strip: function () { return framed || el.parentNode !== stage ? 0 : unit + 8; },
      // Another program lies over the stage's and has the buttons: whether it fills the page by itself. null: none
      cover: function (fills) {
        above = fills;
        show();
      },
      put: function (at) {
        el.style.visibility = at ? '' : 'hidden';
        if (over !== !!(at && at.over)) {
          over = !over;
          el.classList.toggle('over', over);
          wake();
        }
        if (at)
          Object.assign(el.style, { left: at.x + 'px', top: at.y + 'px', right: 'auto', flexDirection: at.up ? 'column' : 'row' });
      },
      place: null, onchange: null, back: null,
    };
    if (framed)
      return api;

    // how many of the buttons there are
    function show() {
      fill.hidden = above === null ? own : above || finger;
      var count = !fill.hidden + !full.hidden;
      el.hidden = !count;
      return count;
    }

    full.hidden = !document.fullscreenEnabled || !root.requestFullscreen;
    api.room(finger, finger);
    try {
      view = localStorage.getItem(key) === 'view';
    } catch (e) {}
    var style = document.createElement('style');
    style.textContent = '.qbrt-size { display: flex; }' +
      '#stage > .qbrt-size { position: absolute; top: 4px; right: 4px; z-index: 1; }' +
      '.qbrt-size[hidden], .qbrt-size > [hidden], #console:not([hidden]) ~ .qbrt-size { display: none; }' +
      '#stage:fullscreen > .qbrt-size { display: none; }' +
      '#size.qbrt-size > button:not([hidden]) { box-sizing: border-box; flex: none; width: ' + unit + 'px; height: ' + unit + 'px; min-height: 0; margin: 0; padding: 0;' +
      ' display: flex; align-items: center; justify-content: center; border: 1px solid #555; border-radius: 4px; background: #222; color: #bbb;' +
      ' cursor: pointer; touch-action: manipulation; }' +
      '#size.qbrt-size > button[aria-pressed=true] { background: #ccc; color: #111; }' +
      '.qbrt-size.over:not(.awake):not(:focus-within) { opacity: 0.15; }' +
      '#stage > .qbrt-size.over:not(.ready):not(:focus-within) { pointer-events: none; }' +
      '#size.qbrt-size > button:hover { border-color: #ccc; }' +
      '#size.qbrt-size > button:focus-visible { outline: 3px solid #6cf; outline-offset: -1px; }';
    document.head.appendChild(style);
    stage.appendChild(el);
    document.addEventListener('fullscreenchange', changed);
    changed();

    ['pointermove', 'pointerdown', 'pointerup', 'pointercancel'].forEach(function (type) { window.addEventListener(type, wake, { capture: true, passive: true }); });
    // a press leaves the focus, and with it a phone's keyboard, where it is
    el.addEventListener('mousedown', function (e) { e.preventDefault(); });
    // The keys on a button are not the program's; a modifier that was pressed there is let go there. Enter and Escape
    // act when they are released, as the space bar does: the program would get the release.
    function hear(e) {
      if (e.type === 'keyup' && /^(Shift|Control|Alt|Meta)$/.test(e.key))
        return;
      e.stopPropagation();
      if (e.key !== 'Tab' && e.key !== ' ')
        e.preventDefault();
      if (e.type === 'keydown') {
        if (!e.repeat)
          down = e.key;
        return;
      }
      if (down === e.key && e.key === 'Enter')
        e.target.click();
      else if (down === e.key && e.key === 'Escape')
        back();
      down = '';
    }
    el.addEventListener('keydown', hear);
    el.addEventListener('keyup', hear);
    window.addEventListener('keydown', function (e) {
      if (e.key !== 'F6' || !e.shiftKey || e.ctrlKey || e.altKey || e.metaKey || page.phase !== 'running' || Module.qbrtState().box ||
          el.parentNode !== stage || !el.offsetWidth || el.style.visibility === 'hidden')
        return;
      e.preventDefault();
      e.stopImmediatePropagation();
      if (!e.repeat)
        (fill.hidden ? full : fill).focus();
    }, true);
    return api;
  })();

  // The site has one page.js for its apps, and an index.html that the browser kept from before the loader does
  // not go with it: get the one that does
  if (!window.qbrtLoad) {
    fetch(location.href, { cache: 'reload' }).then(function (r) { return r.text(); }).then(function (html) {
      if (!/qbrtLoad/.test(html))
        throw new Error('no loader');
      location.reload();
    }).catch(function () { fail('This page does not go with the rest of the site. Reload it.'); });
    return;
  }
  var load = window.qbrtLoad;
  var data = null, wasm = null, shell = null, otherTabs = null;

  window.Module = {
    qbrtProgram: cfg.program,
    noInitialRun: true,
    // console input is askLine's; what else reads the standard input is at its end
    stdin: function () { return null; },
    print: print,
    printErr: function (text) {
      page.errors += text + '\n';
      write(text);
      console.warn(text);
    },
    onAbort: function (what) { fail('The program stopped: ' + what); },
    getPreloadedPackage: function () { return data; },
    instantiateWasm: function (imports, done) {
      WebAssembly.instantiate(wasm, imports).then(function (instance) { done(instance, wasm); })
        .catch(function (e) { fail('The program cannot start: ' + e.message); });
      return {};
    },
    onRuntimeInitialized: function () {
      page.phase = 'ready';
      say(coarse ? 'Tap to start' : 'Click or press a key to start');
      overlay.addEventListener('click', start);
      window.addEventListener('keydown', start);
    },
  };

  // The page's directory, or with config.js's storageUp the directory that many
  // levels above it: a page moved down a level (the gallery's apps/NAME/,
  // docs/adr/1550-*.md) keeps the databases it had.
  function storageKey() {
    var dir = new URL('.', location.href).pathname;
    var up = +cfg.storageUp || 0;
    if (!up)
      return dir;
    var parts = dir.split('/');
    return parts.slice(0, Math.max(1, parts.length - 1 - up)).join('/') + '/';
  }

  function start(e) {
    if (page.phase !== 'ready')
      return;
    if (e)
      e.preventDefault();
    overlay.removeEventListener('click', start);
    window.removeEventListener('keydown', start);
    page.phase = 'running';
    overlay.hidden = true;
    var st = Module.qbrtState;
    page.frames = function () { return st().frames; };
    Module.qbrtStart({
      stage: stage, canvas: canvas, args: args, scale: +params.get('scale') || 0, touch: touch, touchKeys: cfg.touch,
      // the directories kept across visits, in databases of this page's
      // directory (docs/adr/1067-*.md)
      persist: cfg.persist || [], storageKey: storageKey(), startDir: cfg.startDir,
      // config.js's shell: a module whose function shell serves SHELL (docs/adr/1711-*.md)
      shell: shell,
      // and otherTabs, which hears what other tabs did to the kept files (docs/adr/1067-*.md)
      otherTabs: otherTabs,
      askLine: askLine,
      moreText: more,
      size: display,
      // the console text stays only until the program shows its window
      onFirstFrame: function () {
        con.hidden = !keepConsole;
        if (field.parentNode) {
          hideField();
        } else {
          // the keys pressed so far were the window's
          lines = [];
          field.value = '';
        }
      },
      onEnd: function (code) {
        hideField();
        page.phase = 'ended';
        page.exitCode = code;
        con.hidden = false;
        say(code ? 'The program ended with status ' + code : 'The program ended');
      },
    }).catch(function (err) {
      fail('The program stopped: ' + (err && err.message ? err.message : err));
    });
  }

  function text(r) { return r.text(); }
  function bytes(r) { return r.arrayBuffer(); }

  // compiled while it comes, from a server that says what it is
  function compile(r) {
    if (r.headers.get('Content-Type') === 'application/wasm')
      return WebAssembly.compileStreaming(r);
    return r.arrayBuffer().then(function (b) { return WebAssembly.compile(b); });
  }

  // A module of the page. It and the ones it imports are loaded first like every other file, since import() has
  // no limit on time and says little about a failure; the browser then has them.
  function module(url) {
    var seen = {};
    function reach(at) {
      if (seen[at])
        return null;
      seen[at] = true;
      return load(at, text).then(function (source) {
        return Promise.all(Array.from(source.matchAll(/^import .* from '(\..*)';$/gm), function (m) { return reach(new URL(m[1], at).href); }));
      });
    }
    url = new URL(url, document.baseURI).href;
    return reach(url).then(function () {
      return Promise.race([import(url), new Promise(function (_, no) { setTimeout(no, window.qbrtPatience || 30000, new TypeError('no answer')); })]);
    }).catch(function (e) {
      throw e instanceof TypeError ? new Error('Cannot load ' + cfg.shell + '. Check the connection, then reload the page.') : e;
    });
  }

  if (mech === 'jspi' && !jspi)
    say('This browser has no JSPI; the jspi build may not start');
  var name = mech + '/' + cfg.name;
  Promise.all([
    load(name + '.js', text), load(name + '.wasm', compile), cfg.shell ? module(cfg.shell) : {},
    cfg.data ? load(cfg.name + '.data.js', text) : '', cfg.data ? load(cfg.name + '.data', bytes) : null,
  ]).then(function (got) {
    wasm = got[1];
    shell = got[2].shell || null;
    otherTabs = got[2].otherTabs || null;
    data = got[4];
    // the data package's script, when the build has one, is before the program's
    if (cfg.data)
      load.run(got[3], cfg.name + '.data.js');
    load.run(got[0], name + '.js');
  }).catch(load.failed);
})();
