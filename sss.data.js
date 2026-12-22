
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35028}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35028, "end": 39513}, {"filename": "/app/assets/backdrops/tug.png", "start": 39513, "end": 39941}, {"filename": "/app/assets/cmudict-0.txt", "start": 39941, "end": 3756655}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756655, "end": 3766559}, {"filename": "/app/assets/config/abilities.ini", "start": 3766559, "end": 3767555}, {"filename": "/app/assets/config/bosses.ini", "start": 3767555, "end": 3769769}, {"filename": "/app/assets/config/difficulty.ini", "start": 3769769, "end": 3773946}, {"filename": "/app/assets/config/economy.ini", "start": 3773946, "end": 3781784}, {"filename": "/app/assets/config/enemies.ini", "start": 3781784, "end": 3784193}, {"filename": "/app/assets/config/narrator.ini", "start": 3784193, "end": 3785599}, {"filename": "/app/assets/config/powerups.ini", "start": 3785599, "end": 3791903}, {"filename": "/app/assets/config/slingshot.ini", "start": 3791903, "end": 3818787}, {"filename": "/app/assets/config/speech.ini", "start": 3818787, "end": 3825505}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3825505, "end": 3831204}, {"filename": "/app/assets/config/thruster.ini", "start": 3831204, "end": 3832669}, {"filename": "/app/assets/config/upgrades.ini", "start": 3832669, "end": 3834967}, {"filename": "/app/assets/config/waves.ini", "start": 3834967, "end": 3838564}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3838564, "end": 3918234}, {"filename": "/app/assets/custom_words.txt", "start": 3918234, "end": 3919392}, {"filename": "/app/assets/dock_bg.png", "start": 3919392, "end": 4047520}, {"filename": "/app/assets/explosions.txt", "start": 4047520, "end": 4051033}, {"filename": "/app/assets/gametext.txt", "start": 4051033, "end": 4062930}, {"filename": "/app/assets/gamevalues.ini", "start": 4062930, "end": 4064334}, {"filename": "/app/assets/grotuk.png", "start": 4064334, "end": 4123334}, {"filename": "/app/assets/just_juliaing.png", "start": 4123334, "end": 4160650}, {"filename": "/app/assets/models.e3d", "start": 4160650, "end": 4170971}, {"filename": "/app/assets/models/asteroid_02/materials.mtl", "start": 4170971, "end": 4171005}, {"filename": "/app/assets/models/asteroid_02/model.obj", "start": 4171005, "end": 4200013}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4200013, "end": 4206954}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4206954, "end": 4225468}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4225468, "end": 4253000}, {"filename": "/app/assets/music.mus", "start": 4253000, "end": 4279848}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4279848, "end": 4281688}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4281688, "end": 4282803}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4282803, "end": 4284041}, {"filename": "/app/assets/music/theme1.mus", "start": 4284041, "end": 4285223}, {"filename": "/app/assets/music/theme2.mus", "start": 4285223, "end": 4286392}, {"filename": "/app/assets/music/theme3.mus", "start": 4286392, "end": 4287606}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4287606, "end": 4287793}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4287793, "end": 4288009}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4288009, "end": 4288589}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4288589, "end": 4288751}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4288751, "end": 4289219}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4289219, "end": 4289500}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4289500, "end": 4289928}, {"filename": "/app/assets/planet-01-clean.png", "start": 4289928, "end": 4735072}, {"filename": "/app/assets/planet-02-clean.png", "start": 4735072, "end": 5182860}, {"filename": "/app/assets/planet-03-clean.png", "start": 5182860, "end": 5689536}, {"filename": "/app/assets/planet-04-clean.png", "start": 5689536, "end": 6291050}, {"filename": "/app/assets/planet-05-clean.png", "start": 6291050, "end": 6769103}, {"filename": "/app/assets/planet-06-clean.png", "start": 6769103, "end": 7191343}, {"filename": "/app/assets/sequence.txt", "start": 7191343, "end": 7197279}, {"filename": "/app/assets/speech_dict.txt", "start": 7197279, "end": 7211290}, {"filename": "/app/assets/sss-title-final.png", "start": 7211290, "end": 7244397}, {"filename": "/app/assets/tutorial.txt", "start": 7244397, "end": 7246351}], "remote_package_size": 7246351});

  })();
