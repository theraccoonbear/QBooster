// Clang and LLD of build/web-llvm (scripts/web-llvm.sh) under node, for scripts/web-kit-test.sh --compiler own:
// they see this machine's files by their paths.
//
//   const { status, text } = await runOwn('clang', ['-c', ...]);     or 'wasm-ld'
//
// The module, 66 MB, is compiled once. Each run is a new instance of it, with a memory and open files of its own,
// so nothing of a run is left for the next. The instances are in threads: a run takes one that is free, or
// a new one.
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';

export const OWN = fileURLToPath(new URL('../build/web-llvm', import.meta.url));

let module;
const free = [];
export async function runOwn(tool, args, timeout = 600000) {
  module ??= WebAssembly.compile(readFileSync(OWN + '/clang.wasm'));
  const thread = free.pop() ?? new Worker(new URL(import.meta.url), { workerData: await module });
  thread.ref();
  return new Promise((done) => {
    const end = (r) => {
      clearTimeout(timer);
      thread.off('message', answer).off('error', failed).off('exit', failed);
      done(r);
    };
    const answer = (r) => {
      // a thread without work does not keep the process
      thread.unref();
      free.push(thread);
      end(r);
    };
    const failed = (e) => {
      thread.terminate();
      end({ status: 'trap', text: 'the thread ended: ' + e });
    };
    const timer = setTimeout(() => {
      thread.terminate();
      end({ status: 'SIGTERM', text: 'stopped after ' + timeout / 1000 + ' s' });
    }, timeout);
    thread.on('message', answer).on('error', failed).on('exit', failed);
    thread.postMessage({ tool, args });
  });
}

async function run({ tool, args }) {
  // as bytes, not lines: worker.mjs says why
  const said = [], say = (byte) => said.push(byte);
  let status, reason = '';
  try {
    const { FS, NODEFS, callMain } = await new Promise((resolve, reject) => {
      create({
        thisProgram: tool, stdout: say, stderr: say,
        instantiateWasm: (imports, done) => {
          WebAssembly.instantiate(workerData, imports).then((instance) => done(instance, workerData)).catch(reject);
          return {};
        },
      }).then(resolve, reject);
    });
    for (const name of readdirSync('/')) {
      if (['dev', 'proc', 'sys'].includes(name) || !statSync('/' + name, { throwIfNoEntry: false })?.isDirectory())
        continue;
      FS.mkdirTree('/' + name);
      FS.mount(NODEFS, { root: '/' + name }, '/' + name);
    }
    FS.chdir(process.cwd());
    status = callMain(args);
  } catch (e) {
    status = typeof e.status === 'number' ? e.status : 'trap';
    if (status === 'trap')
      reason = String(e);
  }
  parentPort.postMessage({ status, text: Buffer.from(said).toString() + reason });
}

let create;
if (!isMainThread) {
  ({ default: create } = await import('../build/web-llvm/clang.mjs'));
  parentPort.on('message', run);
}
