// Where five of the insertions of source.json go in a person's copy of the IDE's source, so that Run works in the IDE that
// is built from it (docs/adr/1930-*.md). That copy may have been changed, and its editor writes every line in a layout of
// its own. So a place is known by the lines above it: lines of them, and their fingerprint without spaces and in lower
// case. Not one line of the source is here. Run works without one that is optional.
//
// Written by scripts/web-ide-source.mjs --places SOURCE, which takes the insertions of source.json with "inside". Every
// build of the page's IDE compares them with the pinned source.
export const PLACES = [
  {"file":"utilities/build.bas","line":20,"lines":1,"sum":"5c8be0ec7e32522f","text":"web_ide_source"},
  {"file":"qb64pe.bas","line":385,"lines":1,"sum":"6b9c1278cd450be7","text":"DIM SHARED web_ide_queued AS LONG, web_ide_device AS LONG, web_ide_passing AS LONG, web_ide_stopped AS LONG"},
  {"file":"ide/ide_methods.bas","line":1447,"lines":2,"sum":"2d822a280a5495a2","text":"IF web_ide_open& THEN GOTO ctrlOpen","optional":true},
  {"file":"qb64pe.bas","line":13529,"lines":2,"sum":"8432c1df4533c645","text":"IF compfailed THEN IF web_ide_again& THEN compfailed = 0: sendc$ = CHR$(6): GOTO sendcommand"},
  {"file":"qb64pe.bas","line":13529,"lines":2,"sum":"8432c1df4533c645","text":"IF compfailed THEN IF web_ide_error& THEN compfailed = 0: GOTO ideerror"},
];

const plain = (line) => line.replace(/\s+/g, '').toLowerCase();

// 64 bits of the lines, enough to tell the lines of one file apart; it protects nothing
export function fingerprint(lines) {
  let a = 0xdeadbeef, b = 0x41c6ce57;
  for (const c of lines.map(plain).join('\n')) {
    a = Math.imul(a ^ c.charCodeAt(0), 2654435761);
    b = Math.imul(b ^ c.charCodeAt(0), 1597334677);
  }
  a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909);
  b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909);
  return [a, b].map((n) => (n >>> 0).toString(16).padStart(8, '0')).join('');
}

// The number of the line that the insertion goes after; 0 when the lines are not there, or more than once
export function find(lines, { lines: count, sum }) {
  let found = 0;
  for (let end = count; end <= lines.length; end++)
    if (fingerprint(lines.slice(end - count, end)) === sum) {
      if (found)
        return 0;
      found = end;
    }
  return found;
}
