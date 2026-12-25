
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35028}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35028, "end": 39513}, {"filename": "/app/assets/backdrops/tug.png", "start": 39513, "end": 39941}, {"filename": "/app/assets/cmudict-0.txt", "start": 39941, "end": 3756655}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756655, "end": 3766559}, {"filename": "/app/assets/config/abilities.ini", "start": 3766559, "end": 3767555}, {"filename": "/app/assets/config/bosses.ini", "start": 3767555, "end": 3769769}, {"filename": "/app/assets/config/camera.ini", "start": 3769769, "end": 3773549}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773549, "end": 3777726}, {"filename": "/app/assets/config/economy.ini", "start": 3777726, "end": 3785564}, {"filename": "/app/assets/config/enemies.ini", "start": 3785564, "end": 3787973}, {"filename": "/app/assets/config/narrator.ini", "start": 3787973, "end": 3789379}, {"filename": "/app/assets/config/powerups.ini", "start": 3789379, "end": 3795683}, {"filename": "/app/assets/config/slingshot.ini", "start": 3795683, "end": 3823110}, {"filename": "/app/assets/config/speech.ini", "start": 3823110, "end": 3829828}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3829828, "end": 3835527}, {"filename": "/app/assets/config/thruster.ini", "start": 3835527, "end": 3836992}, {"filename": "/app/assets/config/upgrades.ini", "start": 3836992, "end": 3839290}, {"filename": "/app/assets/config/waves.ini", "start": 3839290, "end": 3842887}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3842887, "end": 3922557}, {"filename": "/app/assets/custom_words.txt", "start": 3922557, "end": 3923715}, {"filename": "/app/assets/dock_bg.png", "start": 3923715, "end": 4051843}, {"filename": "/app/assets/explosions.txt", "start": 4051843, "end": 4055356}, {"filename": "/app/assets/gametext.txt", "start": 4055356, "end": 4067253}, {"filename": "/app/assets/gamevalues.ini", "start": 4067253, "end": 4068657}, {"filename": "/app/assets/grotuk.png", "start": 4068657, "end": 4127657}, {"filename": "/app/assets/just_juliaing.png", "start": 4127657, "end": 4164973}, {"filename": "/app/assets/models.e3d", "start": 4164973, "end": 4175294}, {"filename": "/app/assets/models/asteroid_02/materials.mtl", "start": 4175294, "end": 4175328}, {"filename": "/app/assets/models/asteroid_02/model.obj", "start": 4175328, "end": 4204336}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4204336, "end": 4211277}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4211277, "end": 4229791}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4229791, "end": 4257323}, {"filename": "/app/assets/music.mus", "start": 4257323, "end": 4284171}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4284171, "end": 4286011}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4286011, "end": 4287126}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4287126, "end": 4288364}, {"filename": "/app/assets/music/theme1.mus", "start": 4288364, "end": 4289546}, {"filename": "/app/assets/music/theme2.mus", "start": 4289546, "end": 4290715}, {"filename": "/app/assets/music/theme3.mus", "start": 4290715, "end": 4291929}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4291929, "end": 4292116}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4292116, "end": 4292332}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4292332, "end": 4292912}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4292912, "end": 4293074}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4293074, "end": 4293542}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4293542, "end": 4293823}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4293823, "end": 4294251}, {"filename": "/app/assets/planet-01-clean.png", "start": 4294251, "end": 4739395}, {"filename": "/app/assets/planet-02-clean.png", "start": 4739395, "end": 5187183}, {"filename": "/app/assets/planet-03-clean.png", "start": 5187183, "end": 5693859}, {"filename": "/app/assets/planet-04-clean.png", "start": 5693859, "end": 6295373}, {"filename": "/app/assets/planet-05-clean.png", "start": 6295373, "end": 6773426}, {"filename": "/app/assets/planet-06-clean.png", "start": 6773426, "end": 7195666}, {"filename": "/app/assets/sequence.txt", "start": 7195666, "end": 7201602}, {"filename": "/app/assets/speech_dict.txt", "start": 7201602, "end": 7215613}, {"filename": "/app/assets/sss-title-final.png", "start": 7215613, "end": 7248720}, {"filename": "/app/assets/tutorial.txt", "start": 7248720, "end": 7250674}], "remote_package_size": 7250674});

  })();
