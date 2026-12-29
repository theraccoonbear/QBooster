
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
    loadPackage({"files": [{"filename": "/app/assets/.env", "start": 0, "end": 216}, {"filename": "/app/assets/32px/evasive_roll.png", "start": 216, "end": 2293}, {"filename": "/app/assets/32px/fuel_tank.png", "start": 2293, "end": 3850}, {"filename": "/app/assets/32px/hull_armour.png", "start": 3850, "end": 5938}, {"filename": "/app/assets/32px/laser_capacitor.png", "start": 5938, "end": 7824}, {"filename": "/app/assets/32px/nova_pulse.png", "start": 7824, "end": 10092}, {"filename": "/app/assets/32px/rapid_fire.png", "start": 10092, "end": 11884}, {"filename": "/app/assets/32px/refuel.png", "start": 11884, "end": 14244}, {"filename": "/app/assets/32px/shield_capacity.png", "start": 14244, "end": 17078}, {"filename": "/app/assets/32px/shield_regen.png", "start": 17078, "end": 19745}, {"filename": "/app/assets/32px/shields.png", "start": 19745, "end": 22185}, {"filename": "/app/assets/32px/spread_shot.png", "start": 22185, "end": 23911}, {"filename": "/app/assets/32px/thrusters.png", "start": 23911, "end": 25877}, {"filename": "/app/assets/32px/tractor_beam.png", "start": 25877, "end": 27460}, {"filename": "/app/assets/32px/twin_cannons.png", "start": 27460, "end": 29460}, {"filename": "/app/assets/backdrops.txt", "start": 29460, "end": 35029}, {"filename": "/app/assets/backdrops/baggage_cart.png", "start": 35029, "end": 39514}, {"filename": "/app/assets/backdrops/tug.png", "start": 39514, "end": 39942}, {"filename": "/app/assets/cantina/oilspell/mouth.png", "start": 39942, "end": 40133}, {"filename": "/app/assets/cmudict-0.txt", "start": 40133, "end": 3756847}, {"filename": "/app/assets/cogikel_heavy_industries.png", "start": 3756847, "end": 3766751}, {"filename": "/app/assets/config/abilities.ini", "start": 3766751, "end": 3767747}, {"filename": "/app/assets/config/bosses.ini", "start": 3767747, "end": 3769961}, {"filename": "/app/assets/config/camera.ini", "start": 3769961, "end": 3773741}, {"filename": "/app/assets/config/difficulty.ini", "start": 3773741, "end": 3777795}, {"filename": "/app/assets/config/economy.ini", "start": 3777795, "end": 3785044}, {"filename": "/app/assets/config/enemies.ini", "start": 3785044, "end": 3787453}, {"filename": "/app/assets/config/gigs.ini", "start": 3787453, "end": 3791255}, {"filename": "/app/assets/config/narrator.ini", "start": 3791255, "end": 3792661}, {"filename": "/app/assets/config/powerups.ini", "start": 3792661, "end": 3798965}, {"filename": "/app/assets/config/slingshot.ini", "start": 3798965, "end": 3826392}, {"filename": "/app/assets/config/speech.ini", "start": 3826392, "end": 3833110}, {"filename": "/app/assets/config/speech_formants.ini", "start": 3833110, "end": 3838809}, {"filename": "/app/assets/config/thruster.ini", "start": 3838809, "end": 3840274}, {"filename": "/app/assets/config/upgrades.ini", "start": 3840274, "end": 3842572}, {"filename": "/app/assets/config/venues.ini", "start": 3842572, "end": 3845856}, {"filename": "/app/assets/config/waves.ini", "start": 3845856, "end": 3852904}, {"filename": "/app/assets/ctut_game_studios.png", "start": 3852904, "end": 3932574}, {"filename": "/app/assets/custom_words.txt", "start": 3932574, "end": 3933732}, {"filename": "/app/assets/dock_bg.png", "start": 3933732, "end": 4061860}, {"filename": "/app/assets/explosions.txt", "start": 4061860, "end": 4065373}, {"filename": "/app/assets/gametext.txt", "start": 4065373, "end": 4078183}, {"filename": "/app/assets/gamevalues.ini", "start": 4078183, "end": 4079705}, {"filename": "/app/assets/grotuk.png", "start": 4079705, "end": 4138705}, {"filename": "/app/assets/just_juliaing.png", "start": 4138705, "end": 4176021}, {"filename": "/app/assets/models.e3d", "start": 4176021, "end": 4180049}, {"filename": "/app/assets/models_asteroids_v2.e3d", "start": 4180049, "end": 4186990}, {"filename": "/app/assets/models_enemies_v2.e3d", "start": 4186990, "end": 4205504}, {"filename": "/app/assets/models_ships_v2.e3d", "start": 4205504, "end": 4233036}, {"filename": "/app/assets/music.mus", "start": 4233036, "end": 4265265}, {"filename": "/app/assets/music/asteroid-dread2.mus", "start": 4265265, "end": 4267105}, {"filename": "/app/assets/music/previous-asteroid.mus", "start": 4267105, "end": 4268220}, {"filename": "/app/assets/music/previous-levels.mus", "start": 4268220, "end": 4269458}, {"filename": "/app/assets/music/theme1.mus", "start": 4269458, "end": 4270640}, {"filename": "/app/assets/music/theme2.mus", "start": 4270640, "end": 4271809}, {"filename": "/app/assets/music/theme3.mus", "start": 4271809, "end": 4273023}, {"filename": "/app/assets/narrators/narrator/base.png", "start": 4273023, "end": 4273210}, {"filename": "/app/assets/narrators/narrator/eyes.png", "start": 4273210, "end": 4273426}, {"filename": "/app/assets/narrators/narrator/mouth.png", "start": 4273426, "end": 4274006}, {"filename": "/app/assets/narrators/narrator/overlay.png", "start": 4274006, "end": 4274168}, {"filename": "/app/assets/narrators/pilot/base.png", "start": 4274168, "end": 4274636}, {"filename": "/app/assets/narrators/pilot/eyes.png", "start": 4274636, "end": 4274917}, {"filename": "/app/assets/narrators/pilot/mouth.png", "start": 4274917, "end": 4275345}, {"filename": "/app/assets/planet-01-clean.png", "start": 4275345, "end": 4720489}, {"filename": "/app/assets/planet-02-clean.png", "start": 4720489, "end": 5168277}, {"filename": "/app/assets/planet-03-clean.png", "start": 5168277, "end": 5674953}, {"filename": "/app/assets/planet-04-clean.png", "start": 5674953, "end": 6276467}, {"filename": "/app/assets/planet-05-clean.png", "start": 6276467, "end": 6754520}, {"filename": "/app/assets/planet-06-clean.png", "start": 6754520, "end": 7176760}, {"filename": "/app/assets/sequence.txt", "start": 7176760, "end": 7182696}, {"filename": "/app/assets/speech_dict.txt", "start": 7182696, "end": 7197376}, {"filename": "/app/assets/sss-title-final.png", "start": 7197376, "end": 7225979}, {"filename": "/app/assets/tutorial.txt", "start": 7225979, "end": 7227933}], "remote_package_size": 7227933});

  })();
