// What may be shown of the log of a failed build of the QB64-PE IDE (scripts/web-ide.sh; docs/adr/1711-*.md):
// CI's logs are public, and the compilers quote the source that they reject, which is not published
// (docs/adr/1767-*.md). For each error and warning: the file, the line, and the message without anything that can come from
// the source. All else, a line of source, a trace of a shell or an exception, is only counted.
//
// usage: node scripts/web-ide-log.mjs LOG
//   qbooster          FILE:LINE: error: MESSAGE       a word stays when qbooster has it in a message of its own
//   clang             FILE:LINE:COLUMN: KIND: MESSAGE without each quotation, or without all after a quotation mark
//                     that has no partner, and without a text that can be that of an #error, #warning or
//                     #pragma message
//   the linker, emcc  TOOL: KIND: MESSAGE             the same, and nothing after the first colon
//   scripts/web-build.sh, whose messages have no source in them
import { readFileSync, readdirSync } from 'node:fs';

const log = process.argv[2], sources = new URL('../compiler/src/', import.meta.url);
const own = new Set();
for (const name of readdirSync(sources).filter((n) => /\.[ch]$/.test(n)))
  for (const [text] of readFileSync(new URL(name, sources), 'latin1').matchAll(/"(?:\\.|[^"\\\n])*"/g))
    for (const [word] of text.matchAll(/[A-Za-z]+/g))
      own.add(word);

const unquoted = (text) => text.replace(/(^|[\s(])(['"`])((?!\2).)*\2(?=$|[\s,;:.?)\]])/g, '$1...').replace(/(^|[\s(])['"`].*/, '$1...').replace(/['"`].*/, '...');
function shown(line) {
  let m;
  if ((m = /^([^\s:]+:\d+: error: )(.*)$/.exec(line)))
    return m[1] + m[2].split(' ').map((w) => (/^[A-Za-z]+[,.;:]?$/.test(w) && own.has(w.replace(/\W$/, '')) ? w : '...')).join(' ');
  if ((m = /^([^\s:]+:\d+:\d+: (?:fatal error|error|warning): )(.*)$/.exec(line)))
    return m[1] + (/\[-W[a-z][^\]]*\]$|['"]/.test(m[2]) && !/\[-W#/.test(m[2]) ? unquoted(m[2]) : '...');
  if ((m = /^((?:(?:wasm-ld|emcc|clang): )?(?:error|warning): )(?:[^\s:]+\.[ao]: )?(.*)$/.exec(line)))
    return m[1] + unquoted(m[2]).replace(/:.*/, '');
  return /^web-build: /.test(line) ? line.slice(0, 200) : null;
}

const lines = readFileSync(log, 'latin1').split('\n').filter(Boolean), out = lines.map(shown).filter((l) => l !== null);
for (const l of out.slice(0, 30))
  console.log(l);
console.log(`${lines.length - Math.min(out.length, 30)} more lines are only in ${log}`);
