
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 0}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 0, "end": 2077}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2077, "end": 3634}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3634, "end": 5722}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5722, "end": 7608}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7608, "end": 9876}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 9876, "end": 11668}, {"filename": "/app/assets/32px/refuel.png", "start": 11668, "end": 14028}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14028, "end": 16862}, {"filename": "/app/assets/32px/shield_regen.png", "start": 16862, "end": 19529}, {"filename": "/app/assets/32px/shields.png", "start": 19529, "end": 21969}, {"filename": "/app/assets/32px/spread_shot.png", "start": 21969, "end": 23695}, {"filename": "/app/assets/32px/thrusters.png", "start": 23695, "end": 25661}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25661, "end": 27244}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27244, "end": 29244}, {"filename": "/app/assets/backdrops.txt", "start": 29244, "end": 34812}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 34812, "end": 39297}, {"filename": "/app/assets/backdrops/tug.png", "start": 39297, "end": 39725}, {"filename": "/app/assets/cmudict-0.txt", "start": 39725, "end": 3756439}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756439, "end": 3766343}, {"filename": "/app/assets/config/abilities.ini", "start": 3766343, "end": 3767339}, {"filename": "/app/assets/config/bosses.ini", "start": 3767339, "end": 3769553}, {"filename": "/app/assets/config/difficulty.ini", "start": 3769553, "end": 3773730}, {"filename": "/app/assets/config/economy.ini", "start": 3773730, "end": 3781568}, {"filename": "/app/assets/config/enemies.ini", "start": 3781568, "end": 3783977}, {"filename": "/app/assets/config/narrator.ini", "start": 3783977, "end": 3785383}, {"filename": "/app/assets/config/powerups.ini", "start": 3785383, "end": 3791687}, {"filename": "/app/assets/config/slingshot.ini", "start": 3791687, "end": 3818571}, {"filename": "/app/assets/config/speech.ini", "start": 3818571, "end": 3825289}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3825289, "end": 3830988}, {"filename": "/app/assets/config/thruster.ini", "start": 3830988, "end": 3832453}, {"filename": "/app/assets/config/upgrades.ini", "start": 3832453, "end": 3834751}, {"filename": "/app/assets/config/waves.ini", "start": 3834751, "end": 3838348}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3838348, "end": 3918018}, {"filename": "/app/assets/custom_words.txt", "start": 3918018, "end": 3919176}, {"filename": "/app/assets/dock_bg.png", "start": 3919176, "end": 4047304}, {"filename": "/app/assets/explosions.txt", "start": 4047304, "end": 4050817}, {"filename": "/app/assets/gametext.txt", "start": 4050817, "end": 4062714}, {"filename": "/app/assets/gamevalues.ini", "start": 4062714, "end": 4064118}, {"filename": "/app/assets/grotuk.png", "start": 4064118, "end": 4123118}, {"filename": "/app/assets/just_juliaing.png", "start": 4123118, "end": 4160434}, {"filename": "/app/assets/models.e3d", "start": 4160434, "end": 4170755}, {"filename": "/app/assets/models/asteroid_02/materials.mtl", "start": 4170755, "end": 4170789}, {"filename": "/app/assets/models/asteroid_02/model.obj", "start": 4170789, "end": 4199797}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4199797, "end": 4206738}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4206738, "end": 4225252}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4225252, "end": 4252784}, {"filename": "/app/assets/music.mus", "start": 4252784, "end": 4279632}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4279632, "end": 4281472}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4281472, "end": 4282587}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4282587, "end": 4283825}, {"filename": "/app/assets/music/theme1.mus", "start": 4283825, "end": 4285007}, {"filename": "/app/assets/music/theme2.mus", "start": 4285007, "end": 4286176}, {"filename": "/app/assets/music/theme3.mus", "start": 4286176, "end": 4287390}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4287390, "end": 4287577}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4287577, "end": 4287793}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4287793, "end": 4288373}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4288373, "end": 4288535}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4288535, "end": 4289003}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4289003, "end": 4289284}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4289284, "end": 4289712}, {"filename": "/app/assets/planet-01-clean.png", "start": 4289712, "end": 4734856}, {"filename": "/app/assets/planet-02-clean.png", "start": 4734856, "end": 5182644}, {"filename": "/app/assets/planet-03-clean.png", "start": 5182644, "end": 5689320}, {"filename": "/app/assets/planet-04-clean.png", "start": 5689320, "end": 6290834}, {"filename": "/app/assets/planet-05-clean.png", "start": 6290834, "end": 6768887}, {"filename": "/app/assets/planet-06-clean.png", "start": 6768887, "end": 7191127}, {"filename": "/app/assets/sequence.txt", "start": 7191127, "end": 7197063}, {"filename": "/app/assets/speech_dict.txt", "start": 7197063, "end": 7211074}, {"filename": "/app/assets/sss-title-final.png", "start": 7211074, "end": 7244181}, {"filename": "/app/assets/tutorial.txt", "start": 7244181, "end": 7246135}], "remote_package_size": 7246135});

  })();
