// The frame that runs one program of the page beside it (docs/adr/1731-*.md): it takes the module from the
// page and hands it to the browser page code of every other program, page.js and the kit's glue
// (docs/adr/1066-*.md, 1728), which stay as they are. The frame is sandboxed, with an origin of its own.
//
// To the page:   { state: 'loading' }, then 'waiting' when page.js is there too, or 'missing'; after the program
//                has come, 'output' at the first text, frame or question, and at the end 'ended' with the exit status as code, and frames true when it showed a window, 'failed' with a
//                text when the module cannot start, or 'crashed' with a text when it stops by itself in
//                another way than a program ends. 'leave' when Shift+Tab was pressed to leave a message box
//                'ask' with a number as id and a request, when shell has one for the page (docs/adr/1930-*.md),
//                and with shell 'pressed' at each key and click in the frame, which the page does not see
// From the page: { filled }: whether the program's screen fills the frame, at any time after the next one, which has it too
//                { wasm, glue, args, files, shell, filled }: the bytes of the module and of the glue, the program's
//                arguments, files by absolute path that are there before it starts, and the text of a script that serves
//                its SHELL commands: a module whose inside(ask) gives the function that does it. Without one they have no
//                effect. ask(request) is a promise of the page's answer
//                { answer, ... }: that, with the number of the request
//
// It starts only in a frame with an origin of its own. Without the sandbox, any page that frames this file
// could run a module and script with the origin of this site.
(function () {
  'use strict';
  // The browser's own keys (F5) are the program's from here on, not from the start of the runtime: this frame
  // gets the keyboard before that, and a reload loses what is in the page around it. Then the runtime takes
  // them, all but the keys that paste (docs/adr/1709-*.md).
  var take = function (e) {
    if (!e.isComposing)
      e.preventDefault();
  };
  window.addEventListener('keydown', take, true);
  var tell = function (state, more) { parent.postMessage(Object.assign({ state: state }, more), '*'); };
  var once = function (fn) { return function () { var f = fn; fn = function () {}; f.apply(null, arguments); }; };
  var output = once(function () { tell('output'); });
  var started = false;
  var failed = once(function (what) { tell(started ? 'crashed' : 'failed', { text: String(what && (what.message || what.name) || what) }); });

  var asked = {}, questions = 0, shell = null;
  function ask(request) {
    return new Promise(function (done) {
      asked[++questions] = done;
      tell('ask', { id: questions, request: request });
    });
  }

  function begin(given) {
    window.qbrtConfig = { name: 'program', program: '/app/program', args: given.args || [], title: 'Program', filled: given.filled === true };
    // page.js asks for the glue, whose bytes the page has checked, and for the module, which goes in below
    window.qbrtLoad = function (url, read) { return Promise.resolve(/\.js$/.test(url) ? read(new Response(given.glue)) : null); };
    window.qbrtLoad.run = function (text) {
      var glue = document.createElement('script');
      glue.textContent = text;
      document.body.appendChild(glue);
    };
    window.qbrtLoad.failed = failed;
    var script = document.createElement('script');
    script.src = 'page.js';
    script.onload = function () {
      // page.js has made Module and asked for the glue, which has not run yet
      var after = function (name, fn) {
        var was = Module[name];
        Module[name] = function () { fn.apply(null, arguments); return was.apply(null, arguments); };
      };
      after('print', output);
      after('printErr', output);
      after('onAbort', failed);
      Module.qbrtLeave = function () { tell('leave'); };
      Module.instantiateWasm = function (imports, done) {
        WebAssembly.instantiate(given.wasm, imports).then(function (r) { done(r.instance, r.module); }).catch(failed);
        return {};
      };
      var ready = Module.onRuntimeInitialized;
      Module.onRuntimeInitialized = function () {
        ready();
        try {
          // the glue is a plain script, so its file system is a global
          Object.keys(given.files || {}).forEach(function (path) {
            FS.mkdirTree(path.replace(/[^/]*$/, ''));
            FS.writeFile(path, given.files[path]);
          });
        } catch (e) {
          failed(e);
          return;
        }
        var start = Module.qbrtStart;
        Module.qbrtStart = function (options) {
          var first = options.onFirstFrame, ask = options.askLine, end = options.onEnd;
          options.onFirstFrame = function () { first(); output(); };
          if (ask)
            options.askLine = function (text) { output(); return ask(text); };
          options.onEnd = function (code) { end(code); tell('ended', { code: code, frames: Module.qbrtState().frames > 0 }); };
          if (shell)
            options.shell = shell;
          started = true;
          // it listens to the keys when this returns
          var run = start(options);
          window.removeEventListener('keydown', take, true);
          run.catch(failed);
          return run;
        };
        // the click on Run was the gesture that page.js waits for
        document.getElementById('overlay').click();
      };
    };
    if (!given.shell) {
      document.body.appendChild(script);
      return;
    }
    ['keydown', 'pointerdown'].forEach(function (type) {
      window.addEventListener(type, function (e) {
        if (e.isTrusted && !e.repeat)
          tell('pressed');
      }, true);
    });
    import(URL.createObjectURL(new Blob([given.shell], { type: 'text/javascript' }))).then(function (module) {
      shell = module.inside(ask);
      document.body.appendChild(script);
    }).catch(failed);
  }

  if (self.origin !== 'null') {
    document.getElementById('message').textContent = 'This is a part of another page and does not run by itself.';
    failed('its frame is not sandboxed');
    return;
  }
  begin = once(begin);
  window.addEventListener('message', function (e) {
    if (e.source !== parent || !e.data)
      return;
    if (e.data.wasm && e.data.glue) {
      begin(e.data);
    } else if (typeof e.data.filled === 'boolean') {
      // before the program there is nothing to tell: what comes with it is newer
      if (window.qbrtConfig)
        window.qbrtConfig.filled = e.data.filled;
      if (window.qbrtPage)
        window.qbrtPage.display.changed();
    } else if (asked[e.data.answer]) {
      asked[e.data.answer](e.data);
      delete asked[e.data.answer];
    }
  });
  // page.js cannot be loaded after all
  window.addEventListener('error', function (e) {
    if (e.target && e.target.src)
      failed('cannot load ' + e.target.src);
  }, true);
  // page.js before the program: once the page has handed that over, there is nothing left to wait for
  tell('loading');
  var ahead = document.createElement('link');
  ahead.rel = 'preload';
  ahead.as = 'script';
  ahead.onload = function () { tell('waiting'); };
  ahead.onerror = function () { tell('missing'); };
  ahead.href = 'page.js';
  document.head.appendChild(ahead);
})();
