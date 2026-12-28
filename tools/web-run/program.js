// The frame that runs one program of the page beside it (docs/adr/1731-*.md): it takes the module from the
// page and hands it to the browser page code of every other program, page.js and the kit's glue
// (docs/adr/1066-*.md, 1728), which stay as they are. The frame is sandboxed, with an origin of its own.
//
// To the page:   { state: 'waiting' }, then 'output' at the first text or frame, and at the end 'ended'
//                with the exit status as code, 'failed' with a text when the module cannot start, or
//                'crashed' with a text when it stops by itself in another way than a program ends
// From the page: { wasm, args, files }: the module's bytes, the program's arguments, and files by
//                absolute path that are there before it starts
(function () {
  'use strict';
  var tell = function (state, more) { parent.postMessage(Object.assign({ state: state }, more), '*'); };
  var once = function (fn) { return function () { var f = fn; fn = function () {}; f.apply(null, arguments); }; };
  var output = once(function () { tell('output'); });
  var started = false;
  var failed = once(function (what) { tell(started ? 'crashed' : 'failed', { text: String(what && (what.message || what.name) || what) }); });

  function begin(given) {
    window.qbrtConfig = { name: 'program', program: '/app/program', args: given.args || [], title: 'Program' };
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
          var first = options.onFirstFrame, end = options.onEnd;
          options.onFirstFrame = function () { first(); output(); };
          options.onEnd = function (code) { end(code); tell('ended', { code: code }); };
          started = true;
          var run = start(options);
          run.catch(failed);
          return run;
        };
        // the click on Run was the gesture that page.js waits for
        document.getElementById('overlay').click();
      };
    };
    document.body.appendChild(script);
  }

  window.addEventListener('message', once(function (e) { begin(e.data); }));
  // page.js or the glue cannot be loaded
  window.addEventListener('error', function (e) {
    if (e.target && e.target.src)
      failed('cannot load ' + e.target.src);
  }, true);
  tell('waiting');
})();
