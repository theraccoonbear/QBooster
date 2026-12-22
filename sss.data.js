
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
Module['FS_createPath']("/app/assets", "config", true, true);
Module['FS_createPath']("/app/assets", "models", true, true);
Module['FS_createPath']("/app/assets/models", "asteroid_02", true, true);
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 128}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 128, "end": 2205}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2205, "end": 3762}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3762, "end": 5850}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5850, "end": 7736}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7736, "end": 10004}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10004, "end": 11796}, {"filename": "/app/assets/32px/refuel.png", "start": 11796, "end": 14156}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14156, "end": 16990}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16990, "end": 19657}, {"filename": "/app/assets/32px/shields.png", "start": 19657, "end": 22097}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22097, "end": 23823}, {"filename": "/app/assets/32px/thrusters.png", "start": 23823, "end": 25789}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25789, "end": 27372}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27372, "end": 29372}, {"filename": "/app/assets/backdrops.txt", "start": 29372, "end": 34940}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34940, "end": 39425}, {"filename": "/app/assets/backdrops/tug.png", "start": 39425, "end": 39853}, {"filename": "/app/assets/cmudict-0.txt", "start": 39853, "end": 3756567}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756567, "end": 3766471}, {"filename": "/app/assets/config/abilities.ini", "start": 3766471, "end": 3767467}, {"filename": "/app/assets/config/bosses.ini", "start": 3767467, "end": 3769681}, {"filename": "/app/assets/config/difficulty.ini", "start": 3769681, "end": 3773858}, {"filename": "/app/assets/config/economy.ini", "start": 3773858, "end": 3781696}, {"filename": "/app/assets/config/enemies.ini", "start": 3781696, "end": 3784105}, {"filename": "/app/assets/config/narrator.ini", "start": 3784105, "end": 3785511}, {"filename": "/app/assets/config/powerups.ini", "start": 3785511, "end": 3791815}, {"filename": "/app/assets/config/slingshot.ini", "start": 3791815, "end": 3818699}, {"filename": "/app/assets/config/speech.ini", "start": 3818699, "end": 3825417}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3825417, "end": 3831116}, {"filename": "/app/assets/config/thruster.ini", "start": 3831116, "end": 3832581}, {"filename": "/app/assets/config/upgrades.ini", "start": 3832581, "end": 3834879}, {"filename": "/app/assets/config/waves.ini", "start": 3834879, "end": 3838476}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3838476, "end": 3918146}, {"filename": "/app/assets/custom_words.txt", "start": 3918146, "end": 3919304}, {"filename": "/app/assets/dock_bg.png", "start": 3919304, "end": 4047432}, {"filename": "/app/assets/explosions.txt", "start": 4047432, "end": 4050945}, {"filename": "/app/assets/gametext.txt", "start": 4050945, "end": 4062842}, {"filename": "/app/assets/gamevalues.ini", "start": 4062842, "end": 4064246}, {"filename": "/app/assets/grotuk.png", "start": 4064246, "end": 4123246}, {"filename": "/app/assets/just_juliaing.png", "start": 4123246, "end": 4160562}, {"filename": "/app/assets/models.e3d", "start": 4160562, "end": 4170883}, {"filename": "/app/assets/models/asteroid_02/materials.mtl", "start": 4170883, "end": 4170917}, {"filename": "/app/assets/models/asteroid_02/model.obj", "start": 4170917, "end": 4199925}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4199925, "end": 4206866}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4206866, "end": 4225380}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4225380, "end": 4252912}, {"filename": "/app/assets/music.mus", "start": 4252912, "end": 4279760}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4279760, "end": 4281600}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4281600, "end": 4282715}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4282715, "end": 4283953}, {"filename": "/app/assets/music/theme1.mus", "start": 4283953, "end": 4285135}, {"filename": "/app/assets/music/theme2.mus", "start": 4285135, "end": 4286304}, {"filename": "/app/assets/music/theme3.mus", "start": 4286304, "end": 4287518}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4287518, "end": 4287705}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4287705, "end": 4287921}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4287921, "end": 4288501}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4288501, "end": 4288663}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4288663, "end": 4289131}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4289131, "end": 4289412}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4289412, "end": 4289840}, {"filename": "/app/assets/planet-01-clean.png", "start": 4289840, "end": 4734984}, {"filename": "/app/assets/planet-02-clean.png", "start": 4734984, "end": 5182772}, {"filename": "/app/assets/planet-03-clean.png", "start": 5182772, "end": 5689448}, {"filename": "/app/assets/planet-04-clean.png", "start": 5689448, "end": 6290962}, {"filename": "/app/assets/planet-05-clean.png", "start": 6290962, "end": 6769015}, {"filename": "/app/assets/planet-06-clean.png", "start": 6769015, "end": 7191255}, {"filename": "/app/assets/sequence.txt", "start": 7191255, "end": 7197191}, {"filename": "/app/assets/speech_dict.txt", "start": 7197191, "end": 7211202}, {"filename": "/app/assets/sss-title-final.png", "start": 7211202, "end": 7244309}, {"filename": "/app/assets/tutorial.txt", "start": 7244309, "end": 7246263}], "remote_package_size": 7246263});

  })();
