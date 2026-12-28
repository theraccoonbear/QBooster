#!/usr/bin/env node
// Clang or LLD of build/web-llvm (scripts/web-llvm.sh) as a command of this machine, under node, for
// scripts/web-kit-test.sh --compiler own: it sees this machine's files by their paths.
//
// usage: a link named clang or wasm-ld to this file, with that tool's arguments
import { readdirSync, statSync } from 'node:fs';
import { basename } from 'node:path';
import create from '../build/web-llvm/clang.mjs';

const { FS, NODEFS, callMain } = await create({
  thisProgram: basename(process.argv[1]),
  print: (line) => process.stdout.write(line + '\n'), printErr: (line) => process.stderr.write(line + '\n'),
});
for (const name of readdirSync('/')) {
  if (['dev', 'proc', 'sys'].includes(name) || !statSync('/' + name, { throwIfNoEntry: false })?.isDirectory())
    continue;
  FS.mkdirTree('/' + name);
  FS.mount(NODEFS, { root: '/' + name }, '/' + name);
}
FS.chdir(process.cwd());
process.exitCode = callMain(process.argv.slice(2));
