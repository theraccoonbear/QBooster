// The kit for compiling QBooster's C inside a browser page (docs/adr/1728-*.md): writes its
// manifest and files, and compiles and links programs with it as a page does, but with the
// native Clang and LLD of the dev image's emscripten stage.
//
// usage: node scripts/web-kit.mjs pack KIT WORK       called by scripts/web-kit.sh, which says what WORK holds
//        node scripts/web-kit.mjs verify KIT          every file of the manifest is there with its SHA-256, and no other
//        node scripts/web-kit.mjs build KIT OUT.wasm -O0|-O1|-O2 FILE.c
//                                                     FILE.c is what qbooster -o wrote; a split program's parts are found
//                                                     as scripts/cc-program.sh finds them. Prints what the tools print.
//
// In the manifest's argument lists {kit} is the kit's directory, {out} the module to write and
// {objects} the place of the program's objects. scripts/web-kit-test.mjs uses the functions below.
import { createHash } from 'node:crypto';
import { spawn } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { FEW_LOCALS, LOCALS, mostLocals } from '../tools/web-run/build.mjs';
import { OWN, runOwn } from './web-llvm-node.mjs';

// Emscripten's directory, from the emcc on PATH: its acorn parses the glue, and LLVM is beside it.
export const EMSCRIPTEN = (process.env.PATH || '').split(':').find((d) => d && existsSync(join(d, 'emcc.py'))) ||
  die('no emcc on PATH; run it with QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh');
export const LLVM = resolve(EMSCRIPTEN, '../bin');
// the Clang and LLD that build() and link() run: another directory with a clang and a wasm-ld in it, or that of
// our own compiler for the page, is for scripts/web-kit-test.sh --compiler own
export const TOOLS = process.env.QBOOSTER_KIT_LLVM || LLVM;
const acorn = createRequire(join(EMSCRIPTEN, 'package.json'))('acorn');

function die(s) {
  console.error('web-kit: ' + s);
  process.exit(2);
}
export const sha256 = (data) => createHash('sha256').update(data).digest('hex');
export const readManifest = (kit) => JSON.parse(readFileSync(join(kit, 'manifest.json'), 'utf8'));

// The address range of the read-only data, which Emscripten writes into the glue as two numbers
// (libstrings.js: only strings in it are cached). RODATA is what the kit's glue has instead: the
// range of the module that is running.
const BAKED = /\bptr>=(\d+)&&ptr<(\d+)/g;
const RODATA = 'ptr>=wasmExports["__rodata_start"].value&&ptr<wasmExports["__rodata_end"].value';
export const bakedRanges = (glue) => [...glue.matchAll(BAKED)].map((m) => [+m[1], +m[2]]);
export const useModuleRange = (glue) => glue.replace(BAKED, () => RODATA);

// What a glue file expects of a module and gives to it, and its top-level code piece by piece:
// a piece is a statement, one variable of a declaration, one import, or one line of assignWasmExports.
export function readGlue(text) {
  const src = (n) => text.slice(n.start, n.end);
  const imports = new Map(), pieces = [], async = new Set();
  for (const s of acorn.parse(text, { ecmaVersion: 'latest' }).body) {
    if (s.type === 'VariableDeclaration') {
      for (const d of s.declarations) {
        if (d.id.name === 'wasmImports')
          for (const p of d.init.properties) {
            const name = p.key.name ?? p.key.value;
            imports.set(name, src(p.value));
            pieces.push({ kind: 'import', name, text: src(p) });
          }
        else
          pieces.push({ kind: 'var', name: d.id.name ?? src(d.id), text: src(d) });
      }
    } else if (s.type === 'FunctionDeclaration' && s.id.name === 'assignWasmExports') {
      for (const t of s.body.body)
        pieces.push({ kind: 'export', name: src(t).slice(0, 60), text: src(t) });
    } else {
      const e = s.type === 'ExpressionStatement' && s.expression;
      if (e && e.type === 'AssignmentExpression' && e.left.property?.name === 'isAsync' && src(e.right) === 'true')
        async.add(src(e.left.object));
      pieces.push({ kind: 'code', name: src(s).slice(0, 60), text: src(s) });
    }
  }
  const pattern = (name) => {
    const m = new RegExp(name + '=/\\^\\((.*?)\\)\\$/').exec(text);
    if (!m)
      throw new Error('the glue has no ' + name);
    return new RegExp('^(' + m[1] + ')$');
  };
  const exports = [...new Set([...text.matchAll(/\bwasmExports(?:\["(\w+)"\]|\.(\w+))/g)].map((m) => m[1] || m[2]))].sort();
  const suspend = pattern('importPattern'), promise = pattern('exportPattern');
  return {
    pieces, exports,
    imports: [...imports.keys()].sort(),
    suspending: [...imports].filter(([k, v]) => async.has(v) || suspend.test(k)).map(([k]) => k).sort(),
    promising: exports.filter((x) => promise.test(x)),
  };
}

// A linked module's imports and exports.
export async function readModule(bytes) {
  const module = await WebAssembly.compile(bytes);
  const need = WebAssembly.Module.imports(module);
  return {
    bytes, module, need, imports: need.map((i) => i.name).sort(), notFunctions: need.filter((i) => i.kind !== 'function').map((i) => i.name),
    exports: WebAssembly.Module.exports(module).map((e) => e.name).sort(),
  };
}
// A fresh instance's exports, with imports that do nothing.
async function instance(m) {
  const env = {};
  for (const i of m.need)
    (env[i.module] ||= {})[i.name] = () => 0;
  return (await WebAssembly.instantiate(m.module, env)).exports;
}
// The range of its read-only data.
export async function readRange(m) {
  const x = await instance(m);
  return x.__rodata_start && x.__rodata_end ? [x.__rodata_start.value, x.__rodata_end.value] : null;
}
// The memory it starts with, how far that can grow, and where the stack starts: the stack lies
// between the data and the heap, so for the same objects that address follows from its size.
export async function readMemory(m) {
  const x = await instance(m), b = m.bytes;
  let at = 8;
  const leb = () => {
    let v = 0;
    for (let s = 1; ; s *= 128) {
      const c = b[at++];
      v += (c & 127) * s;
      if (c < 128)
        return v;
    }
  };
  while (at < b.length) {
    const id = b[at++], size = leb(), next = at + size;
    if (id === 5) {
      const count = leb(), flags = leb(), first = leb() * 65536, max = flags & 1 ? leb() * 65536 : 0;
      if (count !== 1)
        break;
      return { 'initial memory': first, 'maximum memory': max, 'start of the stack': x.emscripten_stack_get_current() };
    }
    at = next;
  }
  throw new Error('the module does not have one memory of its own');
}

// The arguments with the kit's directory, the module's name and the objects in place.
const fill = (args, kit, out, objects) =>
  args.flatMap((a) => (a === '{objects}' ? objects : [a.replaceAll('{kit}', kit).replaceAll('{out}', out)]));

export function run(cmd, args, options = {}) {
  return new Promise((done) => {
    const p = spawn(cmd, args, { stdio: ['ignore', 'pipe', 'pipe'], timeout: 600000, ...options });
    let text = '';
    const add = (d) => { if (text.length < 200000) text += d; };
    p.stdout.on('data', add);
    p.stderr.on('data', add);
    p.on('error', (e) => done({ status: 127, text: String(e) }));
    p.on('close', (status, signal) => done({ status: status ?? signal, text }));
  });
}

// clang or wasm-ld of a directory like TOOLS
export const runTool = (tools, name, args) => (tools === OWN ? runOwn(name, args) : run(join(tools, name), args));

export const parts = (file) => {
  const p = [...readFileSync(file, 'utf8').matchAll(/^#include "([^"/]*\.\d+\.c)"$/gm)].map((m) => join(dirname(file), m[1]));
  return p.length ? p : [file];
};

const clang = (kit, manifest, tools, options, input, output) =>
  runTool(tools, manifest.compile[0], [...fill(manifest.compile.slice(1), kit), ...options, '-o', output, input]);

// The second compile of a part, in two steps, into the object o, as the page does it (tools/web-run/build.mjs)
export async function compileAgain(kit, o, level, c, manifest = readManifest(kit), { tools = TOOLS } = {}) {
  const r = await clang(kit, manifest, tools, [level, '-emit-llvm'], c, o + '.bc');
  return r.status === 0 ? clang(kit, manifest, tools, FEW_LOCALS, o + '.bc', o) : r;
}

// Compiles FILE.c (its parts one after the other) and links it into OUT; objects is how many were linked, and
// again how many parts were compiled a second time, for a function of more than so many locals, as in the page.
// tools is the directory of the clang and the wasm-ld to run. Both are by name, so that none is taken for another.
export async function build(kit, out, level, file, manifest = readManifest(kit), { locals = LOCALS, tools = TOOLS } = {}) {
  const work = mkdtempSync(join(tmpdir(), 'web-kit-')), objects = [];
  let text = '', again = 0;
  try {
    for (const c of parts(file)) {
      const o = join(work, basename(c, '.c') + '.o');
      let r = await clang(kit, manifest, tools, [level], c, o);
      if (r.status === 0 && mostLocals(readFileSync(o)) > locals) {
        again++;
        text += r.text;
        r = await compileAgain(kit, o, level, c, manifest, { tools });
      }
      text += r.text;
      if (r.status !== 0)
        return { status: r.status, text };
      objects.push(o);
    }
    return await link(kit, out, objects, manifest, { tools }).then((r) => ({ status: r.status, text: text + r.text, objects: objects.length, again }));
  } finally {
    rmSync(work, { recursive: true });
  }
}
export const link = (kit, out, objects, manifest = readManifest(kit), { tools = TOOLS } = {}) =>
  runTool(tools, manifest.link[0], fill(manifest.link.slice(1), kit, out, objects));

const walk = (dir, at = '') => readdirSync(join(dir, at), { withFileTypes: true }).flatMap((e) =>
  (e.isDirectory() ? walk(dir, join(at, e.name)) : [join(at, e.name)])).sort();

export function verify(kit) {
  const files = readManifest(kit).files, bad = [];
  for (const [name, f] of Object.entries(files)) {
    const data = existsSync(join(kit, name)) && readFileSync(join(kit, name));
    if (!data)
      bad.push(name + ' is missing');
    else if (data.length !== f.size || sha256(data) !== f.sha256)
      bad.push(name + ' is not the file of the manifest');
  }
  for (const name of walk(kit))
    if (name !== 'manifest.json' && !files[name])
      bad.push(name + ' is not in the manifest');
  return bad;
}

// The command line of TOOL in a log of emcc's, as a list; no argument here has a space or a quote.
function command(log, tool) {
  const line = readFileSync(log, 'utf8').split('\n').find((l) => new RegExp('(^ |successfully executed )/\\S*/' + tool + ' ').test(l) && !/ --version$| -print-targets$/.test(l));
  if (!line)
    die(log + ' has no ' + tool + ' command');
  const text = line.replace(/^.*?(?=\/\S* )/, '');
  if (/['"\\]/.test(text))
    die('quoted arguments in ' + text);
  return text.trim().split(/ +/);
}

async function pack(kit, work) {
  const put = (from, to) => {
    mkdirSync(dirname(join(kit, to)), { recursive: true });
    copyFileSync(from, join(kit, to));
  };
  const checked = (args, what) => {
    for (const a of args)
      if (a.replace(/\{kit\}[\w./-]*|-iwithsysroot\S*/g, '').includes('/'))
        die('an argument of ' + what + ' with a path the kit does not know: ' + a);
    return args;
  };

  // compile: emcc's own clang command, without its input, output and level
  const cc = command(join(work, 'compile.log'), 'clang').slice(1), compile = ['clang'];
  let sysroot = '';
  for (let i = 0; i < cc.length; i++) {
    if (cc[i] === '-v' || cc[i] === '-O2' || cc[i].endsWith('/program.c') || /^-o./.test(cc[i]))
      continue;
    if (cc[i] === '-o')
      i++;
    else if (cc[i].startsWith('--sysroot='))
      sysroot = cc[i].slice(10), compile.push('--sysroot={kit}/sys', '-resource-dir={kit}/clang');
    else
      compile.push(cc[i] === '-Iruntime/core' ? '-I{kit}/runtime/core' : cc[i]);
  }
  sysroot || die('no --sysroot in the compile command');

  // headers: every file the compile of a program reads, under the directory it is found by
  const resource = readFileSync(join(work, 'resource-dir.txt'), 'utf8').trim();
  for (const h of readFileSync(join(work, 'headers.txt'), 'utf8').split(/[\s\\]+/).filter((f) => f.endsWith('.h'))) {
    const f = resolve(h);
    const at = [[resolve(resource), 'clang'], [resolve(sysroot), 'sys'], [resolve('runtime'), 'runtime']].find(([d]) => f.startsWith(d + '/'));
    at || die('a header from an unknown place: ' + f);
    put(f, at[1] + f.slice(at[0].length));
  }

  // link: emcc's own wasm-ld command; --strip-all stands for the llvm-objcopy and wasm-opt runs after it
  const ld = command(join(work, 'link.log'), 'wasm-ld').slice(1), args = ['wasm-ld', '--strip-all'];
  const dirs = ld.filter((a) => a.startsWith('-L')).map((a) => a.slice(2));
  for (let i = 0; i < ld.length; i++) {
    const a = ld[i];
    if (a === '-o') {
      args.push('-o', '{out}');
      i++;
    } else if (a.endsWith('libemscripten_js_symbols.so')) {
      args.push('{kit}/lib/glue-imports.stub');
    } else if (a.endsWith('/program.o')) {
      args.push('{objects}');
    } else if (/\/libqbrt-browser-jspi\.a$/.test(a)) {
      put(a, 'lib/libqbrt.a');
      args.push('{kit}/lib/libqbrt.a');
    } else if (/^-l/.test(a)) {
      const name = 'lib' + a.slice(2) + '.a', dir = dirs.find((d) => existsSync(join(d, name))) || die('no ' + name);
      put(join(dir, name), 'lib/' + name);
      args.push('{kit}/lib/' + name);
    } else if (!a.startsWith('-L')) {
      args.push(a);
    }
  }

  // glue: the link that keeps the whole runtime, with the read-only range taken from the module
  const made = readFileSync(join(work, 'glue/program.js'), 'utf8');
  const rodata = await readRange(await readModule(readFileSync(join(work, 'glue/program.wasm'))));
  const ranges = bakedRanges(made);
  if (!rodata || !ranges.length || ranges.some((r) => String(r) !== String(rodata)))
    die('the glue has the read-only ranges ' + JSON.stringify(ranges) + ', its module ' + JSON.stringify(rodata) + ': libstrings.js changed');
  const glue = useModuleRange(made);
  if (new RegExp('\\b' + rodata[1] + '\\b').test(glue))
    die('the glue uses the end of the read-only data (' + rodata[1] + ') in another place');
  const g = readGlue(glue);
  mkdirSync(join(kit, 'glue'), { recursive: true });
  writeFileSync(join(kit, 'glue/program.js'), glue);

  // The JavaScript symbols a program may import: only those the glue has, so that a program that
  // needs another fails when it is linked, by name, and not when it is loaded.
  const stub = readFileSync(join(work, 'js-symbols.stub'), 'utf8').trimEnd().split('\n');
  const kept = stub.filter((l) => g.imports.includes(l.split(':')[0]));
  if (stub[0] !== '#STUB' || !kept.length)
    die('js-symbols.stub is not a list of JavaScript symbols');
  writeFileSync(join(kit, 'lib/glue-imports.stub'), [stub[0], ...kept, ''].join('\n'));

  for (const [from, to] of [['LICENSE', 'QBooster.txt'], ['THIRD_PARTY_NOTICES.md', 'QBooster-third-party.md'],
    [join(EMSCRIPTEN, 'LICENSE'), 'Emscripten.txt'], [join(EMSCRIPTEN, 'system/lib/libc/musl/COPYRIGHT'), 'musl.txt'],
    [join(EMSCRIPTEN, 'system/lib/compiler-rt/LICENSE.TXT'), 'LLVM.txt']])
    put(from, 'licenses/' + to);

  const files = {};
  for (const name of walk(kit)) {
    const data = readFileSync(join(kit, name));
    files[name] = { size: data.length, sha256: sha256(data) };
  }
  const versions = JSON.parse(readFileSync(join(work, 'versions.json'), 'utf8'));
  const body = {
    mechanism: 'jspi', versions, compile: checked(compile, 'clang'), link: checked(args, 'wasm-ld'),
    glue: { file: 'glue/program.js', module: 'program.wasm', imports: g.imports, suspending: g.suspending, exports: g.exports, promising: g.promising },
    files,
  };
  writeFileSync(join(kit, 'manifest.json'), JSON.stringify({ format: 1, id: sha256(JSON.stringify(body)), ...body }, null, 1) + '\n');
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const [op, kit, ...rest] = process.argv.slice(2);
  if (op === 'pack' && rest.length === 1) {
    await pack(kit, rest[0]);
  } else if (op === 'verify' && kit && !rest.length) {
    const bad = verify(kit);
    for (const b of bad)
      console.error('web-kit: ' + b);
    process.exitCode = bad.length ? 1 : 0;
  } else if (op === 'build' && rest.length === 3) {
    const r = await build(kit, ...rest);
    process.stdout.write(r.text);
    process.exitCode = r.status === 0 ? 0 : 1;
  } else {
    die('usage: node scripts/web-kit.mjs pack KIT WORK | verify KIT | build KIT OUT.wasm -O0|-O1|-O2 FILE.c');
  }
}
