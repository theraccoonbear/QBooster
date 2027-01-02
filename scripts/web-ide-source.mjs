// Makes the scratch copy of the QB64-PE IDE's source for its browser build (docs/adr/1711-*.md), called
// by scripts/web-ide.sh. The source it reads is never changed. Nothing it writes may be committed or
// published: the copy is QB64-PE's source.
//
// usage: node scripts/web-ide-source.mjs [--data DIR] SOURCE OUT   write the copy to OUT, which must not exist
//        node scripts/web-ide-source.mjs --sites SOURCE            print the list of SHELL sites
//        node scripts/web-ide-source.mjs --places SOURCE           print the list of own-places.mjs
//   SOURCE is the source/ directory of the pinned install.
//   --data DIR: where source.json, standins.mjs, own-places.mjs, shell-sites.txt and insert.bas are (default tools/web-ide)
//
// source.json, without any line of the source:
//   files       the SHA-256 of each file that is changed
//   insertions  { file, line, text }: text goes after that line (0: before the first); those of one line in their order here. Those
//               with "inside" also go into the source that a person builds in the page; own-places.mjs has their places.
//               "optional" too: without its place there the others are made all the same (own.mjs)
//   append      the file at whose end insert.bas goes
// standins.mjs: its STANDINS, keywords that qbooster does not translate yet, until their issues are done
// shell-sites.txt: FILE:LINE SHA-256 of each line with a SHELL or _SHELLHIDE. A command that the IDE
// gives there has to be served by tools/web-ide/shell.mjs or be reported by it, so after a change of the
// pin each difference is read before the list is written again with --sites.
//
// Everything is checked before anything is written; each difference is one line on stderr with the file's
// name, and the exit status is 1.
import { createHash } from 'node:crypto';
import { cpSync, existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join, relative, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { find, fingerprint } from '../tools/web-ide/own-places.mjs';
import { names, replacer } from '../tools/web-ide/standins.mjs';

const args = process.argv.slice(2);
const usage = () => {
  console.error('usage: web-ide-source.mjs [--data DIR] SOURCE OUT | --sites SOURCE | --places SOURCE');
  process.exit(2);
};
let dir = 'tools/web-ide', onlySites = false, onlyPlaces = false;
while (args[0]?.startsWith('--')) {
  const option = args.shift();
  if (option === '--data' && args.length)
    dir = args.shift();
  else if (option === '--sites')
    onlySites = true;
  else if (option === '--places')
    onlyPlaces = true;
  else
    usage();
}
if (args.length !== (onlySites || onlyPlaces ? 1 : 2))
  usage();
const [source, out] = args;

const sha256 = (data) => createHash('sha256').update(data).digest('hex');
// bytes as characters: the source is not UTF-8
const read = (path) => readFileSync(join(source, path), 'latin1');
const paths = readdirSync(source, { recursive: true, withFileTypes: true })
  .filter((e) => e.isFile() && /\.(bas|bi|bm)$/i.test(e.name)).map((e) => relative(source, join(e.parentPath, e.name))).sort();

const sites = [];
for (const path of paths)
  read(path).split('\n').forEach((line, i) => {
    if (names(line, 'SHELL', '_SHELLHIDE'))
      sites.push(`${path}:${i + 1} ${sha256(Buffer.from(line.replace(/\r$/, ''), 'latin1'))}`);
  });
if (onlySites) {
  console.log(sites.join('\n'));
  process.exit(0);
}

const { files, insertions, append } = JSON.parse(readFileSync(join(dir, 'source.json'), 'utf8'));
// with the fewest lines above it that are in the file only once
const places = insertions.filter((i) => i.inside && paths.includes(i.file)).map(({ file, line, text, optional }) => {
  const lines = read(file).split('\n'), above = (count) => ({ file, line, lines: count, sum: fingerprint(lines.slice(line - count, line)), text, optional });
  let count = 1;
  while (count < line && find(lines, above(count)) !== line)
    count++;
  return above(count);
});
if (onlyPlaces) {
  console.log(places.map((p) => `  ${JSON.stringify(p)},`).join('\n'));
  process.exit(0);
}
const { PLACES } = await import(pathToFileURL(resolve(dir, 'own-places.mjs')));
const { STANDINS: standins } = await import(pathToFileURL(resolve(dir, 'standins.mjs')));
const replace = replacer(standins);
const wrong = [];
const known = readFileSync(join(dir, 'shell-sites.txt'), 'utf8').split('\n').filter(Boolean);
for (const [path, want] of Object.entries(files)) {
  const got = paths.includes(path) ? sha256(readFileSync(join(source, path))) : 'no such file';
  if (got !== want)
    wrong.push(`${path}: not the file the insertions are for: its SHA-256 is ${got}, not ${want}`);
}
for (const site of sites.filter((s) => !known.includes(s)))
  wrong.push(`${site.split(' ')[0]}: a SHELL that is not in shell-sites.txt, or a changed one`);
for (const site of known.filter((s) => !sites.includes(s)))
  wrong.push(`${site.split(' ')[0]}: no longer the SHELL that shell-sites.txt has there`);

if (JSON.stringify(PLACES) !== JSON.stringify(places))
  wrong.push('own-places.mjs: not the places of the insertions with "inside" in this source; --places prints them');

const changed = new Map();
for (const path of paths) {
  const { text, uses } = replace(read(path)), lines = text.split('\n');
  standins.forEach((s, n) => {
    if (uses[n] !== (s.uses[path] ?? 0))
      wrong.push(`${path}: ${uses[n]} uses of ${s.word}, not ${s.uses[path] ?? 0} as in standins.mjs (#${s.issue})`);
  });
  const here = insertions.filter((i) => i.file === path);
  const count = lines.length;
  // from the last to the first, so that the numbers stay right
  for (const { line, text } of here.reverse().sort((a, b) => b.line - a.line)) {
    if (line > count)
      wrong.push(`${path}: no line ${line} to insert after`);
    lines.splice(line, 0, text);
  }
  if (path === append)
    lines.push(...readFileSync(join(dir, 'insert.bas'), 'latin1').split('\n'));
  if (here.length || path === append || uses.some(Boolean)) {
    if (!files[path])
      wrong.push(`${path}: changed, but source.json has no SHA-256 for it`);
    changed.set(path, lines.join('\n'));
  }
}
for (const path of new Set([append, ...insertions.map((i) => i.file)]))
  if (!paths.includes(path))
    wrong.push(`${path}: not there, but source.json has an insertion for it`);

if (wrong.length) {
  for (const line of wrong)
    console.error('web-ide-source: ' + line);
  process.exit(1);
}
if (existsSync(out)) {
  console.error(`web-ide-source: ${out} is already there; nothing was changed`);
  process.exit(1);
}
cpSync(source, out, { recursive: true });
for (const [path, text] of changed)
  writeFileSync(join(out, path), text, 'latin1');
