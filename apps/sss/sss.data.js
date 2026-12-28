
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
      var PACKAGE_NAME = '/home/runner/work/QBooster/QBooster/build/web/sss.data';
      var REMOTE_PACKAGE_BASE = 'sss.data';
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
Module['FS_createPath']("/app", "assets", true, true);
Module['FS_createPath']("/app/assets", "32px", true, true);
Module['FS_createPath']("/app/assets", "backdrops", true, true);
Module['FS_createPath']("/app/assets", "cantina", true, true);
Module['FS_createPath']("/app/assets/cantina", "oilspell", true, true);
Module['FS_createPath']("/app/assets", "config", true, true);
Module['FS_createPath']("/app/assets", "music", true, true);
Module['FS_createPath']("/app/assets", "narrators", true, true);
Module['FS_createPath']("/app/assets/narrators", "narrator", true, true);
Module['FS_createPath']("/app/assets/narrators", "pilot", true, true);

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
          Module['removeRunDependency']('datafile_/home/runner/work/QBooster/QBooster/build/web/sss.data');
      }
      Module['addRunDependency']('datafile_/home/runner/work/QBooster/QBooster/build/web/sss.data');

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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35029}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35029, "end": 39514}, {"filename": "/app/assets/backdrops/tug.png", "start": 39514, "end": 39942}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 39942, "end": 40133}, {"filename": "/app/assets/cmudict-0.txt", "start": 40133, "end": 3756847}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756847, "end": 3766751}, {"filename": "/app/assets/config/abilities.ini", "start": 3766751, "end": 3767747}, {"filename": "/app/assets/config/bosses.ini", "start": 3767747, "end": 3769961}, {"filename": "/app/assets/config/camera.ini", "start": 3769961, "end": 3773741}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773741, "end": 3777918}, {"filename": "/app/assets/config/economy.ini", "start": 3777918, "end": 3788196}, {"filename": "/app/assets/config/enemies.ini", "start": 3788196, "end": 3790605}, {"filename": "/app/assets/config/gigs.ini", "start": 3790605, "end": 3794163}, {"filename": "/app/assets/config/narrator.ini", "start": 3794163, "end": 3795569}, {"filename": "/app/assets/config/powerups.ini", "start": 3795569, "end": 3801873}, {"filename": "/app/assets/config/slingshot.ini", "start": 3801873, "end": 3829300}, {"filename": "/app/assets/config/speech.ini", "start": 3829300, "end": 3836018}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3836018, "end": 3841717}, {"filename": "/app/assets/config/thruster.ini", "start": 3841717, "end": 3843182}, {"filename": "/app/assets/config/upgrades.ini", "start": 3843182, "end": 3845480}, {"filename": "/app/assets/config/venues.ini", "start": 3845480, "end": 3848764}, {"filename": "/app/assets/config/waves.ini", "start": 3848764, "end": 3855812}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3855812, "end": 3935482}, {"filename": "/app/assets/custom_words.txt", "start": 3935482, "end": 3936640}, {"filename": "/app/assets/dock_bg.png", "start": 3936640, "end": 4064768}, {"filename": "/app/assets/explosions.txt", "start": 4064768, "end": 4068281}, {"filename": "/app/assets/gametext.txt", "start": 4068281, "end": 4081091}, {"filename": "/app/assets/gamevalues.ini", "start": 4081091, "end": 4082613}, {"filename": "/app/assets/grotuk.png", "start": 4082613, "end": 4141613}, {"filename": "/app/assets/just_juliaing.png", "start": 4141613, "end": 4178929}, {"filename": "/app/assets/models.e3d", "start": 4178929, "end": 4182957}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4182957, "end": 4189898}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4189898, "end": 4208412}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4208412, "end": 4235944}, {"filename": "/app/assets/music.mus", "start": 4235944, "end": 4268173}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4268173, "end": 4270013}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4270013, "end": 4271128}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4271128, "end": 4272366}, {"filename": "/app/assets/music/theme1.mus", "start": 4272366, "end": 4273548}, {"filename": "/app/assets/music/theme2.mus", "start": 4273548, "end": 4274717}, {"filename": "/app/assets/music/theme3.mus", "start": 4274717, "end": 4275931}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4275931, "end": 4276118}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4276118, "end": 4276334}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4276334, "end": 4276914}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4276914, "end": 4277076}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4277076, "end": 4277544}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4277544, "end": 4277825}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4277825, "end": 4278253}, {"filename": "/app/assets/planet-01-clean.png", "start": 4278253, "end": 4723397}, {"filename": "/app/assets/planet-02-clean.png", "start": 4723397, "end": 5171185}, {"filename": "/app/assets/planet-03-clean.png", "start": 5171185, "end": 5677861}, {"filename": "/app/assets/planet-04-clean.png", "start": 5677861, "end": 6279375}, {"filename": "/app/assets/planet-05-clean.png", "start": 6279375, "end": 6757428}, {"filename": "/app/assets/planet-06-clean.png", "start": 6757428, "end": 7179668}, {"filename": "/app/assets/sequence.txt", "start": 7179668, "end": 7185604}, {"filename": "/app/assets/speech_dict.txt", "start": 7185604, "end": 7200284}, {"filename": "/app/assets/sss-title-final.png", "start": 7200284, "end": 7228887}, {"filename": "/app/assets/tutorial.txt", "start": 7228887, "end": 7230841}], "remote_package_size": 7230841});

  })();
