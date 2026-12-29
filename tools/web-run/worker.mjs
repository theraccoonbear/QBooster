// The web worker that runs the tools of a build in the page: qbooster, clang and wasm-ld, each as
// WebAssembly over files in memory. build.mjs starts it and is the only one that talks to it
// (docs/adr/1731-*.md).
//
// In:  { init: { clang, qbooster, files } } once: the compiled modules by file name, the two loaders'
//      source, and the files clang and wasm-ld see in every run (the kit and the compiler's headers), by
//      absolute path; then one { tool, args, files, out }: files by absolute path, and the directory in the
//      root whose files are the result. qbooster runs in /src, so that its messages have the name alone.
// Out: { failed: text } when a loader does not start; else { status, text, reason, files, memory }:
//      the exit status, what the tool printed, the files of out and the size its memory grew to. A tool that
//      stops abnormally (a trap, no memory left) has the status 'trap', and reason the exception's text.
let clang, qbooster, modules, common;

const text = new TextDecoder();
const load = (source) => import(URL.createObjectURL(new Blob([source], { type: 'text/javascript' })));

// { 'a/b': data } as nested objects
function tree(files) {
  const root = {};
  for (const [path, data] of Object.entries(files)) {
    const names = path.split('/').filter(Boolean), last = names.pop();
    names.reduce((dir, name) => (dir[name] ??= {}), root)[last] = data;
  }
  return root;
}

// A tool of the Clang package. The package's own functions compile its modules again in every worker
// and keep nothing between runs, so its parts are used: one instance, with a fresh memory, per run.
async function runLlvm(args, files, out) {
  const env = new clang.Environment();
  env.args = ['llvm', ...args];
  env.root = clang.directoryFromTree({ [out.slice(1)]: {}, ...tree({ ...common, ...files }) });
  adaptFiles(env);
  let said = '', memory;
  env.stdin = null;
  env.stdout = env.stderr = (bytes) => { if (bytes && said.length < 200000) said += text.decode(bytes); };
  const command = await clang.instantiate((name) => modules.clang[name], { runtime: env.exports }, async (module, imports) => {
    const instance = await WebAssembly.instantiate(module, imports);
    memory ??= instance.exports.memory;
    return instance;
  });
  let status = 0, reason = '';
  try {
    command.run.run();
  } catch (e) {
    if (e instanceof clang.Exit) {
      status = e.code;
    } else {
      status = 'trap';
      reason = String(e);
    }
  }
  return {
    status, text: said, reason, memory: memory?.buffer.byteLength ?? 0,
    files: Object.fromEntries(Object.entries(env.root.files[out.slice(1)].files).map(([name, f]) => [name, f.data.slice()])),
  };
}

// Two things of the package's files in memory, changed once per worker. It ignores '..' in a path,
// so qbrt.h does not find ../gfx/qbrt_gfx.h. And it writes a file by copying all of it for each 4096
// bytes, which takes seconds for an object of 10 MB: Writer has a buffer that doubles.
let adapted = false;
function adaptFiles({ root, exports: { fs, io } }) {
  if (adapted)
    return;
  adapted = true;
  const dirs = root.constructor.prototype, traverse = dirs.traverse;
  dirs.traverse = function (path, options) {
    const names = [];
    for (const name of path.split('/'))
      name === '..' ? names.pop() : names.push(name);
    return traverse.call(this, names.join('/'), options);
  };
  class Writer extends io.OutputStream {
    constructor(file, offset) {
      super();
      this.file = file;
      this.at = Number(offset);
    }
    write(bytes) {
      const f = this.file, size = Math.max(f.data.length, this.at + bytes.length);
      if (f.room?.buffer !== f.data.buffer || f.room.length < size) {
        f.room = new Uint8Array(Math.max(size, 2 * f.data.length, 65536));
        f.room.set(f.data);
      }
      f.data = f.room.subarray(0, size);
      f.data.set(bytes, this.at);
      this.at += bytes.length;
    }
    checkWrite() {
      return 4096;
    }
  }
  fs.Descriptor.prototype.writeViaStream = function (offset) {
    return new Writer(this.entry, offset);
  };
}

// The commands that the clang driver would start; it cannot start any in WebAssembly.
async function runClang(args, files, out) {
  const plan = await runLlvm(['clang', '-###', ...args], files, out);
  const lines = plan.text.split('\n').filter((l) => l.startsWith(' "'));
  if (plan.status !== 0 || lines.length !== 1)
    return { ...plan, status: plan.status || 1 };
  // the first word is the driver's own path, which is empty here
  const command = [...lines[0].matchAll(/ (?:"((?:[^"\\]|\\.)*)"|([^ "]+))/g)].map((m) => m[2] ?? m[1].replace(/\\(.)/g, '$1'));
  return runLlvm(command.slice(command[0] === '' ? 1 : 0), files, out);
}

// A tool built with Emscripten, in a new instance: its loader, its module and the name it is started by,
// and the directory it runs in
async function runEmscripten(create, module, name, dir, args, files, out) {
  let reason = '', status;
  // byte by byte: for print and printErr Emscripten plays a terminal, for whose width clang breaks its lines
  const said = [], say = (byte) => { if (said.length < 200000) said.push(byte); };
  const m = await new Promise((resolve, reject) => {
    create({
      thisProgram: name, stdout: say, stderr: say,
      instantiateWasm: (imports, done) => {
        WebAssembly.instantiate(module, imports).then((instance) => done(instance, module)).catch(reject);
        return {};
      },
    }).then(resolve, reject);
  });
  for (const [path, data] of Object.entries(files)) {
    m.FS.mkdirTree(path.replace(/[^/]*$/, ''));
    // not a copy: this worker has no other run (build.mjs), and the data came to it as a copy
    m.FS.writeFile(path, data, { canOwn: true });
  }
  m.FS.mkdirTree(out);
  // not there when every file has an absolute path
  m.FS.mkdirTree(dir);
  m.FS.chdir(dir);
  try {
    status = m.callMain(args);
  } catch (e) {
    status = typeof e.status === 'number' ? e.status : 'trap';
    if (status === 'trap')
      reason = String(e);
  }
  const names = m.FS.readdir(out).filter((name) => m.FS.isFile(m.FS.stat(out + '/' + name).mode));
  return { status, text: text.decode(Uint8Array.from(said)), reason, memory: m.HEAPU8.length, files: Object.fromEntries(names.map((name) => [name, m.FS.readFile(out + '/' + name)])) };
}

// The compiler of scripts/web-llvm.sh is one program for both tools, which goes by the name it is started
// by; its driver needs no other process. The interim one is the package of scripts/fetch-web-clang.sh.
const isOwn = () => clang.default !== undefined;
const runOwn = (name, args, files, out) => runEmscripten(clang.default, modules.clang['clang.wasm'], name, '/', args, { ...common, ...files }, out);
const tools = {
  qbooster: (...run) => runEmscripten(qbooster.default, modules.qbooster, 'qbooster', '/src', ...run),
  clang: (...run) => (isOwn() ? runOwn('clang', ...run) : runClang(...run)),
  'wasm-ld': (args, ...rest) => (isOwn() ? runOwn('wasm-ld', args, ...rest) : runLlvm(['wasm-ld', ...args], ...rest)),
};

async function init(given) {
  common = given.files;
  modules = { clang: given.clang.modules, qbooster: given.qbooster.module };
  clang = await load(given.clang.loader);
  qbooster = await load(given.qbooster.loader);
}

let started;
self.onmessage = async ({ data }) => {
  if (data.init) {
    started = init(data.init);
    started.catch((e) => self.postMessage({ failed: String(e) }));
    return;
  }
  await started;
  let r;
  try {
    r = await tools[data.tool](data.args, data.files, data.out);
  } catch (e) {
    r = { status: 'trap', text: '', reason: String(e), files: {}, memory: 0 };
  }
  self.postMessage(r, Object.values(r.files).map((f) => f.buffer));
};
