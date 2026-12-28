// Makes the scratch copy of the QB64-PE IDE's source for its browser build (docs/adr/1711-*.md), called
// by scripts/web-ide.sh. The source it reads is never changed. Nothing it writes may be committed or
// published: the copy is QB64-PE's source.
//
// usage: node scripts/web-ide-source.mjs [--data DIR] SOURCE OUT   write the copy to OUT, which must not exist
//        node scripts/web-ide-source.mjs --sites SOURCE            print the list of SHELL sites
//   SOURCE is the source/ directory of the pinned install.
//   --data DIR: where source.json, shell-sites.txt and insert.bas are (default tools/web-ide)
//
// source.json, without any line of the source:
//   files       the SHA-256 of each file that is changed
//   insertions  { file, line, text }: text goes after that line (0: before the first)
//   append      the file at whose end insert.bas goes
//   standins    keywords that qbooster does not translate yet, until their issues are done:
//               { word, value, call, issue, uses }: value replaces the word, with call its arguments
//               in parentheses too, outside strings and comments; uses is how often each file has it
// shell-sites.txt: FILE:LINE SHA-256 of each line with a SHELL or _SHELLHIDE. A command that the IDE
// gives there has to be served by tools/web-ide/shell.mjs or be reported by it, so after a change of the
// pin each difference is read before the list is written again with --sites.
//
// Everything is checked before anything is written; each difference is one line on stderr with the file's
// name, and the exit status is 1.
import { createHash } from 'node:crypto';
import { cpSync, existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join, relative } from 'node:path';

const args = process.argv.slice(2);
const usage = () => {
  console.error('usage: web-ide-source.mjs [--data DIR] SOURCE OUT | --sites SOURCE');
  process.exit(2);
};
let dir = 'tools/web-ide', onlySites = false;
while (args[0]?.startsWith('--')) {
  const option = args.shift();
  if (option === '--data' && args.length)
    dir = args.shift();
  else if (option === '--sites')
    onlySites = true;
  else
    usage();
}
if (args.length !== (onlySites ? 1 : 2))
  usage();
const [source, out] = args;

const sha256 = (data) => createHash('sha256').update(data).digest('hex');
// bytes as characters: the source is not UTF-8
const read = (path) => readFileSync(join(source, path), 'latin1');
const paths = readdirSync(source, { recursive: true, withFileTypes: true })
  .filter((e) => e.isFile() && /\.(bas|bi|bm)$/i.test(e.name)).map((e) => relative(source, join(e.parentPath, e.name))).sort();

// fn applied to the code of a line, with each string and the comment as one character above the bytes
const HELD = 0x1000;
function code(line, fn) {
  const kept = [];
  const plain = line.replace(/"[^"]*"?|'.*|(?<![^\s:])REM\b.*/gis, (s) => String.fromCharCode(HELD + kept.push(s) - 1));
  return Array.from(fn(plain), (c) => kept[c.charCodeAt(0) - HELD] ?? c).join('');
}
const word = (w) => new RegExp('(?<![\\w.])' + w.replace(/[$]/g, '\\$&').replace(/ /g, ' +') + '(?![\\w$])', 'gi');

const sites = [];
for (const path of paths)
  read(path).split('\n').forEach((line, i) => code(line, (plain) => {
    if (word('SHELL').test(plain) || word('_SHELLHIDE').test(plain))
      sites.push(`${path}:${i + 1} ${sha256(Buffer.from(line.replace(/\r$/, ''), 'latin1'))}`);
    return plain;
  }));
if (onlySites) {
  console.log(sites.join('\n'));
  process.exit(0);
}

const { files, insertions, append, standins } = JSON.parse(readFileSync(join(dir, 'source.json'), 'utf8'));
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

const changed = new Map();
for (const path of paths) {
  const uses = standins.map(() => 0);
  const lines = read(path).split('\n').map((line) => code(line, (plain) => {
    standins.forEach((s, n) => {
      // an argument may itself have parentheses, up to three deep
      const inside = '(?:[^()]|\\((?:[^()]|\\((?:[^()]|\\([^()]*\\))*\\))*\\))*';
      const what = s.call ? new RegExp(word(s.word).source + '\\s*\\(' + inside + '\\)', 'gi') : word(s.word);
      plain = plain.replace(what, () => { uses[n]++; return s.value; });
    });
    return plain;
  }));
  standins.forEach((s, n) => {
    if (uses[n] !== (s.uses[path] ?? 0))
      wrong.push(`${path}: ${uses[n]} uses of ${s.word}, not ${s.uses[path] ?? 0} as in source.json (#${s.issue})`);
  });
  const here = insertions.filter((i) => i.file === path);
  const count = lines.length;
  for (const { line, text } of here.sort((a, b) => b.line - a.line)) {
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
