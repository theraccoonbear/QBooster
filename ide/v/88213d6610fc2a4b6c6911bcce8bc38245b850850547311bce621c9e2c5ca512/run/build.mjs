// Builds a BASIC program into a WebAssembly module inside the page (docs/adr/1731-*.md):
// qbooster writes C, clang compiles each part of it, wasm-ld links them with the kit
// (docs/adr/1728-*.md). The tools run in web workers (worker.mjs). Nothing here knows the page around it.
//
//   const builder = new Builder({ workers: 2, onprogress: (step, done, total) => {} });
//   const { wasm, glue } = await builder.build('program.bas', { 'program.bas': source });
//   builder.cancel();        // stops a build; build() then fails with the kind 'stopped'
//
// build(main, files, { keep: false }) leaves the objects that are kept as they are.
// build(main, files): files by a path relative to the folder the program is translated in, or absolute, as
// text or bytes; main is one of them. It gives { wasm, glue, parts, compiled, text, memory, ms }: the module, the
// kit's script that runs it, both as bytes, the number of parts of C, the names of those compiled now, what
// the C tools printed, the largest memory of a tool in bytes and the time of each step. It fails with a
// BuildError. The next build() works after any failure, also one started at once.
//
// The files the tools need are downloaded at the first build, from this file's directory, and checked
// against the SHA-256 sums in files.json (scripts/web-run.sh writes it). A file with a url in files.json
// (scripts/web-pack.mjs) comes from there, compressed with gzip in packed bytes; the sum is that of the
// unpacked file, and the url has it in its name, so the browser may keep the file for as long as it likes. Objects are kept as long as the
// Builder: a part is compiled again only when it, a file all parts share, the arguments, the kit or the
// compiler changed.

// kind   what failed
// program   qbooster rejects the program: text has its messages, FILE:LINE: error: ...
// c, link   clang or wasm-ld rejects what qbooster wrote, a defect in QBooster: text has the tool's output,
//           part the name of the part
// memory, time   a tool ran out of memory, or was stopped after the time limit
// tool      a tool ended abnormally in another way
// download  a file could not be fetched, or is not the file of files.json
// stopped   cancel()
export class BuildError extends Error {
  constructor(kind, message, text = '', part = '') {
    super(message);
    Object.assign(this, { kind, text, part });
  }
}

// A browser refuses a module with a function of more than 50,000 locals, its parameters among them. At -O0
// clang puts many intermediate values in a local of their own, set once and read once, so module-level code
// of some thousand lines can have more. Such a part is compiled again in two steps: clang writes the same
// intermediate code as before with -emit-llvm, and makes the object from it with FEW_LOCALS. At -O1 the passes
// that keep values on WebAssembly's stack and let them share locals run. The code is marked optnone, as all of
// -O0's, so the passes that would change it leave it alone, and -disable-llvm-passes switches off those over
// the whole module, which can evaluate floating point with other results (docs/adr/1731-*.md). Not for every
// part: a long function takes longer this way.
export const LOCALS = 49000;
export const FEW_LOCALS = ['-O1', '-Xclang', '-disable-llvm-passes', '-Wno-unused-command-line-argument'];

// The most locals that a function in an object declares, from the object's code section (id 10): for each
// function its size, the number of groups, and for each group the number of locals and their type, a byte
export function mostLocals(object) {
  let at = 8, most = 0;
  const number = () => {
    let value = 0, scale = 1, byte;
    do {
      byte = object[at++];
      value += (byte & 127) * scale;
      scale *= 128;
    } while (byte > 127);
    return value;
  };
  while (at < object.length) {
    const id = object[at++], size = number(), end = at + size;
    for (let functions = id === 10 ? number() : 0; functions > 0; functions--) {
      const bytes = number(), next = at + bytes;
      let locals = 0;
      for (let groups = number(); groups > 0; groups--) {
        locals += number();
        at++;
      }
      most = Math.max(most, locals);
      at = next;
    }
    at = end;
  }
  return most;
}

const TOOLS = { qbooster: 'QBooster', clang: 'The C compiler', 'wasm-ld': 'The linker' };
const GLUE = 'kit/glue/program.js';
const encoder = new TextEncoder(), decoder = new TextDecoder();
const hex = async (data) => [...new Uint8Array(await crypto.subtle.digest('SHA-256', data))].map((b) => b.toString(16).padStart(2, '0')).join('');

// Whether a run ended for want of memory. The tools' messages quote the program, which can say anything:
// so only a whole line counts that a tool prints by itself. A line with a part of the program in it starts
// with a file name and a line number, or for Clang's own quotes with a line number. LLVM stops with a
// trap, or says that it cannot open a file, which then must be one of paths, those the tool was given.
const NO_MEMORY = {
  qbooster: ['qbooster: error: out of memory'],
  llvm: ['LLVM ERROR: out of memory', 'libc++abi: bad_alloc was thrown in -fno-exceptions mode'],
};
const NO_ROOM = {
  clang: /^(?:\/[^\s:]+:\d+:\d+: )?fatal error: cannot open file '(\/[^\s']+)': Out of memory$/,
  'wasm-ld': /^wasm-ld: error: (?:cannot open|cannot open output file|failed to open) (\/\S+): Out of memory$/,
};
function outOfMemory(tool, { status, text, reason }, paths) {
  if (status === 0)
    return false;
  if (status === 'trap' && /out of memory/i.test(reason))
    return true;
  return text.split('\n').some((line) => {
    if (tool === 'qbooster')
      return NO_MEMORY.qbooster.includes(line);
    if (status === 'trap')
      return NO_MEMORY.llvm.includes(line);
    // an #include "../gfx/a.h" gives a path with .. in it
    return paths.has(NO_ROOM[tool].exec(line)?.[1].replace(/[^/]+\/\.\.\//g, ''));
  });
}

export class Builder {
  #options;
  #tools = null;      // once downloaded: { init, manifest, glue, extra, id }
  #workers = [];      // { worker, job }, one while a tool runs: job is { resolve, reject, timer }
  #objects = new Map();
  #build = null;      // the AbortController of the running build

  // workers: parts compiled at a time; level: clang's; locals: a part with a function of more than these is
  // compiled again with FEW_LOCALS; seconds: the limit for one run of a tool
  constructor({ workers = 2, level = '-O0', locals = LOCALS, seconds = 120, onprogress = () => {} } = {}) {
    this.#options = { workers, level, locals, seconds, onprogress };
  }

  async build(main, files, { keep = true } = {}) {
    if (this.#build)
      throw new Error('a build is running');
    const stop = this.#build = new AbortController();
    const stopped = new Promise((_, reject) => stop.signal.addEventListener('abort', () => reject(stop.signal.reason)));
    try {
      return await Promise.race([this.#steps(main, files, keep, stop.signal), stopped]);
    } catch (e) {
      // the other parts' compiles are of no use, and no new one starts
      stop.abort(e);
      for (const w of this.#workers)
        this.#drop(w);
      throw e;
    } finally {
      this.#build = null;
    }
  }

  // stops the running build; false when there is none
  cancel() {
    this.#build?.abort(new BuildError('stopped', 'Stopped.'));
    return this.#build !== null;
  }

  async #steps(main, files, keep, signal) {
    const { workers, level, locals } = this.#options, ms = {};
    const onprogress = (...at) => {
      if (!signal.aborted)
        this.#options.onprogress(...at);
    };
    let last = performance.now(), memory = 0;
    const step = (name) => {
      const now = performance.now();
      ms[name] = now - last;
      last = now;
    };
    // not kept until it is there: a build after a cancelled one starts a download of its own
    if (!this.#tools)
      this.#tools = await this.#load(signal, onprogress);
    const tools = this.#tools;
    const run = async (tool, ...rest) => {
      signal.throwIfAborted();
      const r = await this.#run(tools, tool, ...rest);
      memory = Math.max(memory, r.memory);
      return r;
    };
    step('load');

    onprogress('translate');
    const src = Object.fromEntries(Object.entries(files).map(([name, data]) => [name.startsWith('/') ? name : '/src/' + name, typeof data === 'string' ? encoder.encode(data) : data]));
    // --watchdog: a loop without input or output still lets the page's events in (docs/adr/1062-*.md)
    const c = await run('qbooster', ['--watchdog', main, '-o', '/out/program.c'], src, '/out');
    if (c.status !== 0)
      throw new BuildError('program', 'The program has an error.', c.text.trim());
    step('translate');

    // a program in parts (docs/adr/1309-*.md): program.c includes them, for a compile in one piece
    const names = [...decoder.decode(c.files['program.c']).matchAll(/^#include "([^"/]*\.\d+\.c)"$/gm)].map((m) => m[1]);
    const parts = names.length ? names : ['program.c'];
    const shared = Object.fromEntries(Object.entries(c.files).filter(([name]) => name !== 'program.c' && !parts.includes(name)).map(([name, data]) => ['/w/' + name, data]));
    const kit = this.#fill(tools.manifest.compile), args = [...kit, level];
    const base = await hex(encoder.encode(JSON.stringify([tools.id, args, await Promise.all(Object.entries(shared).map(async ([n, d]) => [n, await hex(d)]))])));
    const objects = new Map(), todo = [];
    for (const name of parts) {
      const key = base + name + await hex(c.files[name]), object = this.#objects.get(key);
      objects.set(name, { key, object });
      if (!object)
        todo.push(name);
    }
    // the largest first, so that the last to end is short
    todo.sort((a, b) => c.files[b].length - c.files[a].length);
    const queue = todo.slice();
    let text = '', done = 0;
    onprogress('compile', 0, todo.length);
    await Promise.all(Array.from({ length: Math.min(workers, todo.length) }, async () => {
      for (let name; (name = queue.shift());) {
        const compile = async (options, input, given, output = 'part.o') => {
          const o = await run('clang', [...options, '-o', '/out/' + output, '/w/' + input], given, '/out', name);
          if (o.status !== 0)
            throw new BuildError('c', `Internal error: the C compiler rejected ${name}, a part of the C that QBooster wrote. This is a defect in QBooster, not in the program.`, o.text.trim(), name);
          return { text: o.text, data: o.files[output] };
        };
        const source = { ...shared, ['/w/' + name]: c.files[name] };
        let o = await compile(args, name, source);
        text += o.text;
        if (mostLocals(o.data) > locals) {
          const code = name.replace(/c$/, 'bc');
          try {
            o = await compile([...args, '-emit-llvm'], name, source, code);
            o = await compile([...kit, ...FEW_LOCALS], code, { ['/w/' + code]: o.data });
          } catch (e) {
            if (e.kind === 'time')
              e.message += ' A procedure in it, or the code outside procedures, is so long that it needed a second, slower compile. Split into shorter procedures, it compiles faster.';
            throw e;
          }
          text += o.text;
        }
        objects.get(name).object = o.data;
        onprogress('compile', ++done, todo.length);
      }
    }));
    step('compile');
    // only this program's objects: an editor's older versions would pile up
    if (keep)
      this.#objects = new Map([...objects.values()].map((o) => [o.key, o.object]));

    onprogress('link');
    const input = Object.fromEntries([...objects].map(([name, o]) => ['/w/' + name.replace(/c$/, 'o'), o.object]));
    const l = await run('wasm-ld', this.#fill(tools.manifest.link, [...Object.keys(input), ...tools.extra]), input, '/out');
    if (l.status !== 0)
      throw new BuildError('link', 'Internal error: the program could not be linked. This is a defect in QBooster, not in the program.', l.text.trim());
    step('link');
    return { wasm: l.files['program.wasm'], glue: tools.glue, parts: parts.length, compiled: todo, text: text + l.text, memory, ms };
  }

  // the kit's argument list without the tool's name
  #fill(args, objects = []) {
    return args.slice(1).flatMap((a) => (a === '{objects}' ? objects : [a.replaceAll('{kit}', '/kit').replaceAll('{out}', '/out/program.wasm')]));
  }

  async #load(signal, onprogress) {
    if (!crypto.subtle)
      throw new BuildError('download', 'This page can check its downloads only on a secure address: https, or localhost.');
    // read() gives what is in the answer, or null when that is damaged. A download that fails, or that is damaged,
    // is started once more, past what the browser keeps: that may be the damaged file, or the answer that there
    // is none. So is one from which nothing comes for a while. What counts is the time without anything from any
    // of the downloads, as they wait for each other: over a slow connection all of them may take minutes. For the
    // tests, window.qbrtPatience is another limit, in ms.
    const patience = globalThis.qbrtPatience ?? 30000;
    let heard = 0;
    const get = async (path, read, url = path, first = 'default') => {
      let failed;
      for (const cache of [first, 'reload']) {
        const silent = new AbortController();
        heard = performance.now();
        const watch = setInterval(() => performance.now() - heard > patience && silent.abort(), patience / 20);
        try {
          const r = await fetch(new URL(url, import.meta.url), { signal: AbortSignal.any([signal, silent.signal]), cache });
          heard = performance.now();
          if (!r.ok)
            throw new Error(`the server answered ${r.status}`);
          const got = await read(r);
          signal.throwIfAborted();
          if (got !== null)
            return got;
          failed = `${path} is not the file this page was made with: its checksum differs`;
        } catch (e) {
          signal.throwIfAborted();
          const why = silent.signal.aborted ? `nothing came for ${Math.round(patience / 1000)} seconds` : e instanceof TypeError ? 'the connection failed' : e.message;
          failed = `Cannot download ${path}: ${why}`;
          // a change of the network breaks every connection, and takes a moment
          if (cache !== 'reload')
            await new Promise((go) => setTimeout(go, patience / 15));
        } finally {
          clearInterval(watch);
        }
        signal.throwIfAborted();
      }
      throw new BuildError('download', failed + '. Check the connection and try again.');
    };
    const text = async (r) => {
      const decode = new TextDecoder(), reader = r.body.getReader();
      let all = '';
      for (let chunk; !(chunk = await reader.read()).done;) {
        all += decode.decode(chunk.value, { stream: true });
        heard = performance.now();
      }
      return all;
    };
    const [list, worker] = await Promise.all([get('files.json', async (r) => JSON.parse(await text(r))), get('worker.mjs', text)]);
    const total = Object.values(list.files).reduce((sum, f) => sum + (f.packed ?? f.size), 0);
    let done = 0;
    const count = (n) => {
      heard = performance.now();
      onprogress('download', done = Math.min(done + n, total), total);
    };
    count(0);
    // the bytes of a stream, or null when it has another length
    const collect = async (stream, size, onchunk) => {
      const bytes = new Uint8Array(size), reader = stream.getReader();
      let at = 0;
      for (let chunk; !(chunk = await reader.read()).done;) {
        if (at + chunk.value.length <= size)
          bytes.set(chunk.value, at);
        at += chunk.value.length;
        onchunk?.(chunk.value.length);
      }
      return at === size ? bytes : null;
    };
    const unpack = async (r, size) => {
      const chunks = [], reader = r.body.getReader();
      for (let chunk; !(chunk = await reader.read()).done;) {
        chunks.push(chunk.value);
        count(chunk.value.length);
      }
      const file = new Blob(chunks), [a, b] = new Uint8Array(await file.slice(0, 2).arrayBuffer());
      // a server may name the compression in a header, and then the browser has unpacked the file already
      if (a !== 0x1f || b !== 0x8b)
        return collect(file.stream(), size);
      // damaged: DecompressionStream fails
      return collect(file.stream().pipeThrough(new DecompressionStream('gzip')), size).catch(() => null);
    };
    const data = Object.fromEntries(await Promise.all(Object.entries(list.files).map(async ([path, f]) => {
      const read = async (r) => {
        const bytes = await (f.url ? unpack(r, f.size) : collect(r.body, f.size, count));
        return bytes && await hex(bytes) === f.sha256 ? bytes : null;
      };
      // a file with an address of its own is good whatever its age
      return [path, await get(path, read, f.url, f.url ? 'force-cache' : 'default')];
    })));
    const compile = (path) => WebAssembly.compile(data[path]);
    const paths = Object.keys(data), under = (dir) => paths.filter((p) => p.startsWith(dir));
    const modules = {};
    for (const p of under('clang/').filter((q) => q.endsWith('.wasm')))
      modules[p.slice(6)] = await compile(p);
    // a compiler of another LLVM version than the kit's brings its own headers and objects
    const own = under('clang/include/').length > 0, extra = under('clang/').filter((p) => p.endsWith('.o'));
    const kit = under('kit/').filter((p) => p !== 'kit/manifest.json' && p !== GLUE && !(own && p.startsWith('kit/clang/')));
    const files = Object.fromEntries([...kit, ...under('clang/include/').map((p) => 'kit/' + p), ...extra].map((p) => ['/' + p, data[p.replace(/^kit\/clang/, own ? 'clang' : 'kit/clang')]]));
    return {
      manifest: JSON.parse(decoder.decode(data['kit/manifest.json'])), glue: data[GLUE], id: list.id, extra: extra.map((p) => '/' + p),
      worker: URL.createObjectURL(new Blob([worker], { type: 'text/javascript' })),
      init: {
        files, clang: { modules, loader: data['clang/clang.mjs'] },
        qbooster: { module: await compile('qbooster/qbooster.wasm'), loader: data['qbooster/qbooster.mjs'] },
      },
    };
  }

  // One run of a tool, in a worker of its own. The worker ends with the run: until then the browser may keep the
  // memory of the finished tool, and for many builds it did (docs/adr/1731-*.md)
  async #run(tools, tool, args, files, out, part = '') {
    const job = {}, result = new Promise((resolve, reject) => Object.assign(job, { resolve, reject }));
    const w = { worker: new Worker(tools.worker, { type: 'module' }), job };
    this.#workers.push(w);
    w.worker.onerror = (e) => {
      e.preventDefault();
      // its script has no checksum: it is downloaded again
      this.#tools = null;
      job.reject(new BuildError('download', 'The worker that runs the compiler did not start: ' + (e.message || 'the browser does not say why') + '.'));
    };
    w.worker.onmessage = ({ data }) => {
      if (data.failed)
        job.reject(new BuildError('tool', 'The compiler did not start.', data.failed));
      else
        job.resolve(data);
    };
    w.worker.postMessage({ init: tools.init });
    const { seconds } = this.#options, of = part && ` (${part})`;
    job.timer = setTimeout(() => job.reject(new BuildError('time', `${TOOLS[tool]} was stopped after ${seconds} seconds${of}.`, '', part)), seconds * 1000);
    w.worker.postMessage({ tool, args, files, out });
    try {
      const r = await result;
      const text = (r.text + '\n' + r.reason).trim();
      if (outOfMemory(tool, r, new Set([...Object.keys(tools.init.files), ...Object.keys(files), ...args])))
        throw new BuildError('memory', `${TOOLS[tool]} ran out of memory${of}.`, text, part);
      if (r.status === 'trap')
        throw new BuildError('tool', `Internal error: ${TOOLS[tool].replace(/^The/, 'the')} ended abnormally${of}.`, text, part);
      this.#drop(w);
      return r;
    } finally {
      clearTimeout(job.timer);
    }
  }

  #drop(w) {
    clearTimeout(w.job.timer);
    w.worker.terminate();
    this.#workers = this.#workers.filter((x) => x !== w);
  }
}
