#!/usr/bin/env node
// Clang or LLD of build/web-llvm (scripts/web-llvm.sh) as a command of this machine, under node, for
// scripts/web-kit-test.sh --compiler own: it sees this machine's files by their paths.
//
// usage: a link named clang or wasm-ld to this file, with that tool's arguments
import { readdirSync, statSync, writeSync } from 'node:fs';
import { basename } from 'node:path';
import create from '../build/web-llvm/clang.mjs';

// as bytes, not lines: worker.mjs says why
const said = { 1: [], 2: [] };
const { FS, NODEFS, callMain } = await create({
  thisProgram: basename(process.argv[1]), stdout: (byte) => said[1].push(byte), stderr: (byte) => said[2].push(byte),
});
for (const name of readdirSync('/')) {
  if (['dev', 'proc', 'sys'].includes(name) || !statSync('/' + name, { throwIfNoEntry: false })?.isDirectory())
    continue;
  FS.mkdirTree('/' + name);
  FS.mount(NODEFS, { root: '/' + name }, '/' + name);
}
FS.chdir(process.cwd());
process.exitCode = callMain(process.argv.slice(2));
for (const to of [1, 2])
  for (let data = Buffer.from(said[to]); data.length;)
    data = data.subarray(writeSync(to, data));
