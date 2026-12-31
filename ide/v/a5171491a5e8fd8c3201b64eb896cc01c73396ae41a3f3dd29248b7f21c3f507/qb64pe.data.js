
  var Module = typeof Module !== 'undefined' ? Module : {};

  if (!Module['expectedDataFileDownloads']) Module['expectedDataFileDownloads'] = 0;
  Module['expectedDataFileDownloads']++;
  (() => {
    // Do not attempt to redownload the virtual filesystem data when in a pthread or a Wasm Worker context.
    var isPthread = typeof ENVIRONMENT_IS_PTHREAD !== 'undefined' && ENVIRONMENT_IS_PTHREAD;
    var isWasmWorker = typeof ENVIRONMENT_IS_WASM_WORKER !== 'undefined' && ENVIRONMENT_IS_WASM_WORKER;
    if (isPthread || isWasmWorker) return;
    async function loadPackage(metadata) {

      var PACKAGE_PATH = '';
      if (typeof window === 'object') {
        PACKAGE_PATH = window['encodeURIComponent'](window.location.pathname.substring(0, window.location.pathname.lastIndexOf('/')) + '/');
      } else if (typeof process === 'undefined' && typeof location !== 'undefined') {
        // web worker
        PACKAGE_PATH = encodeURIComponent(location.pathname.substring(0, location.pathname.lastIndexOf('/')) + '/');
      }
      var PACKAGE_NAME = '/home/runner/work/QBooster/QBooster/build/web-ide/new/qb64pe.data';
      var REMOTE_PACKAGE_BASE = 'qb64pe.data';
      var REMOTE_PACKAGE_NAME = Module['locateFile'] ? Module['locateFile'](REMOTE_PACKAGE_BASE, '') : REMOTE_PACKAGE_BASE;
      var REMOTE_PACKAGE_SIZE = metadata['remote_package_size'];

      async function fetchRemotePackage(packageName, packageSize) {
        
        if (!Module['dataFileDownloads']) Module['dataFileDownloads'] = {};
        try {
          var response = await fetch(packageName);
        } catch (e) {
          throw new Error(`Network Error: ${packageName}`, {e});
        }
        if (!response.ok) {
          throw new Error(`${response.status}: ${response.url}`);
        }

        const chunks = [];
        const headers = response.headers;
        const total = Number(headers.get('Content-Length') || packageSize);
        let loaded = 0;

        Module['setStatus'] && Module['setStatus']('Downloading data...');
        const reader = response.body.getReader();

        while (1) {
          var {done, value} = await reader.read();
          if (done) break;
          chunks.push(value);
          loaded += value.length;
          Module['dataFileDownloads'][packageName] = {loaded, total};

          let totalLoaded = 0;
          let totalSize = 0;

          for (const download of Object.values(Module['dataFileDownloads'])) {
            totalLoaded += download.loaded;
            totalSize += download.total;
          }

          Module['setStatus'] && Module['setStatus'](`Downloading data... (${totalLoaded}/${totalSize})`);
        }

        const packageData = new Uint8Array(chunks.map((c) => c.length).reduce((a, b) => a + b, 0));
        let offset = 0;
        for (const chunk of chunks) {
          packageData.set(chunk, offset);
          offset += chunk.length;
        }
        return packageData.buffer;
      }

      var fetchPromise;
      var fetched = Module['getPreloadedPackage'] && Module['getPreloadedPackage'](REMOTE_PACKAGE_NAME, REMOTE_PACKAGE_SIZE);

      if (!fetched) {
        // Note that we don't use await here because we want to execute the
        // the rest of this function immediately.
        fetchPromise = fetchRemotePackage(REMOTE_PACKAGE_NAME, REMOTE_PACKAGE_SIZE);
      }

    async function runWithFS(Module) {

      function assert(check, msg) {
        if (!check) throw new Error(msg);
      }
Module['FS_createPath']("/", "app", true, true);
Module['FS_createPath']("/app", "internal", true, true);
Module['FS_createPath']("/app/internal", "c", true, true);
Module['FS_createPath']("/app/internal/c", "parts", true, true);
Module['FS_createPath']("/app/internal/c/parts", "core", true, true);
Module['FS_createPath']("/app/internal/c/parts/core", "gl_header_for_parsing", true, true);
Module['FS_createPath']("/app/internal/c/parts/core/gl_header_for_parsing", "temp", true, true);
Module['FS_createPath']("/app/internal", "support", true, true);
Module['FS_createPath']("/app/internal/support", "color", true, true);
Module['FS_createPath']("/app/internal/support", "include", true, true);
Module['FS_createPath']("/app/internal/support", "vwatch", true, true);
Module['FS_createPath']("/app/internal", "temp", true, true);
Module['FS_createPath']("/app", "settings", true, true);

      async function processPackageData(arrayBuffer) {
        assert(arrayBuffer, 'Loading data file failed.');
        assert(arrayBuffer.constructor.name === ArrayBuffer.name, 'bad input to processPackageData ' + arrayBuffer.constructor.name);
        var byteArray = new Uint8Array(arrayBuffer);
        var curr;
        // Reuse the bytearray from the XHR as the source for file reads.
          for (var file of metadata['files']) {
            var name = file['filename'];
            var data = byteArray.subarray(file['start'], file['end']);
            // canOwn this data in the filesystem, it is a slice into the heap that will never change
        Module['FS_createDataFile'](name, null, data, true, true, true);
          }
          Module['removeRunDependency']('datafile_/home/runner/work/QBooster/QBooster/build/web-ide/new/qb64pe.data');
      }
      Module['addRunDependency']('datafile_/home/runner/work/QBooster/QBooster/build/web-ide/new/qb64pe.data');

      if (!Module['preloadResults']) Module['preloadResults'] = {};

      Module['preloadResults'][PACKAGE_NAME] = {fromCache: false};
      if (!fetched) {
        fetched = await fetchPromise;
      }
      await processPackageData(fetched);

    }
    // Detect whether the module JS file has already been loaded.
    if (Module['FS_createPath']) {
      runWithFS(Module);
    } else {
      if (!Module['preRun']) Module['preRun'] = [];
      Module['preRun'].push(runWithFS); // FS is not initialized yet, wait for it
    }

    }
    loadPackage({"files": [{"filename": "/app/internal/c/parts/core/gl_header_for_parsing/gl.h", "start": 0, "end": 46423}, {"filename": "/app/internal/c/parts/core/gl_header_for_parsing/readme.txt", "start": 46423, "end": 46847}, {"filename": "/app/internal/c/parts/core/gl_header_for_parsing/temp/gl_helper_code.h", "start": 46847, "end": 87572}, {"filename": "/app/internal/c/parts/core/gl_header_for_parsing/temp/gl_kit.bas", "start": 87572, "end": 129021}, {"filename": "/app/internal/c/parts/core/gl_header_for_parsing/temp/readme.txt", "start": 129021, "end": 129081}, {"filename": "/app/internal/support/color/color0.bi", "start": 129081, "end": 129496}, {"filename": "/app/internal/support/color/color32.bi", "start": 129496, "end": 138210}, {"filename": "/app/internal/support/include/afterlastline.bm", "start": 138210, "end": 146263}, {"filename": "/app/internal/support/include/aftermain.bas", "start": 146263, "end": 147155}, {"filename": "/app/internal/support/include/beforefirstline.bi", "start": 147155, "end": 159995}, {"filename": "/app/internal/support/vwatch/vwatch.bi", "start": 159995, "end": 160566}, {"filename": "/app/internal/support/vwatch/vwatch.bm", "start": 160566, "end": 201278}, {"filename": "/app/internal/support/vwatch/vwatch_stub.bm", "start": 201278, "end": 201341}, {"filename": "/app/internal/temp/web-ide.txt", "start": 201341, "end": 201374}, {"filename": "/app/settings/config.ini", "start": 201374, "end": 203487}], "remote_package_size": 203487});

  })();
