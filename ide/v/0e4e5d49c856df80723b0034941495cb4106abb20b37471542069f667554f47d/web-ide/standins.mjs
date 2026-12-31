// Keywords of the QB64-PE IDE's source that qbooster does not translate yet, and what stands in for each until its issue
// is done (docs/adr/1711-*.md, 5). scripts/web-ide-source.mjs puts them into the scratch copy that the page is built from,
// and own.mjs into what the page builds of a person's copy of the source (docs/adr/1929-*.md).
//
// value replaces the word, with call its arguments in parentheses too, outside strings and comments. uses is how often
// each file of the pinned source has it.
export const STANDINS = [
  {"word":"_RESIZE OFF","value":"web_ide_nothing","issue":701,"uses":{"ide/ide_methods.bas":4}},
  {"word":"_RESIZE ON","value":"web_ide_nothing","issue":701,"uses":{"ide/ide_methods.bas":2}},
  {"word":"_RESIZE","value":"0","issue":701,"uses":{"ide/ide_methods.bas":7}},
  {"word":"_RESIZEWIDTH","value":"0","issue":701,"uses":{"ide/ide_methods.bas":1}},
  {"word":"_RESIZEHEIGHT","value":"0","issue":701,"uses":{"ide/ide_methods.bas":1}},
  {"word":"_WINDOWHASFOCUS","value":"-1","issue":702,"uses":{"ide/ide_methods.bas":8}},
  {"word":"_OPENHOST","value":"0","call":true,"issue":342,"uses":{"ide/ide_methods.bas":2}},
  {"word":"_OPENCONNECTION","value":"0","call":true,"issue":342,"uses":{"ide/ide_methods.bas":1}},
  {"word":"_CONNECTED","value":"0","call":true,"issue":342,"uses":{"ide/ide_methods.bas":2}},
  {"word":"_STATUSCODE","value":"0","call":true,"issue":342,"uses":{"ide/wiki/wiki_methods.bas":1}},
  {"word":"_RED","value":"0","call":true,"issue":335,"uses":{"utilities/const_eval.bas":1}},
  {"word":"_GREEN","value":"0","call":true,"issue":335,"uses":{"utilities/const_eval.bas":1}},
  {"word":"_BLUE","value":"0","call":true,"issue":335,"uses":{"utilities/const_eval.bas":1}},
  {"word":"_ALPHA","value":"0","call":true,"issue":335,"uses":{"utilities/const_eval.bas":1}},
  {"word":"_DEFLATE$","value":"\"\"","call":true,"issue":329,"uses":{"qb64pe.bas":1}},
  {"word":"_COMPILEDATE$","value":"\"\"","issue":332,"uses":{"ide/ide_methods.bas":1}},
  {"word":"_COMPILETIME$","value":"\"\"","issue":332,"uses":{"ide/ide_methods.bas":1}},
  {"word":"DEF SEG = 0","value":"web_ide_nothing","issue":341,"uses":{"ide/ide_methods.bas":1}},
];

// With each string and the comment of a line as one character above the bytes
const HELD = 0x1000;
function code(line, fn) {
  const kept = [];
  const plain = line.replace(/"[^"]*"?|'.*|(?<![^\s:])REM\b.*/gis, (s) => String.fromCharCode(HELD + kept.push(s) - 1));
  return Array.from(fn(plain), (c) => kept[c.charCodeAt(0) - HELD] ?? c).join('');
}
const pattern = (w) => '(?<![\\w.])' + w.replace(/[$]/g, '\\$&').replace(/ /g, ' +') + '(?![\\w$])';
// an argument may itself have parentheses, up to three deep
const inside = '(?:[^()]|\\((?:[^()]|\\((?:[^()]|\\([^()]*\\))*\\))*\\))*';

// Whether the code of a line has one of the words, outside strings and comments
export function names(line, ...words) {
  let found = false;
  code(line, (plain) => {
    found = words.some((w) => new RegExp(pattern(w), 'i').test(plain));
    return plain;
  });
  return found;
}

// A function of a text, a character for each byte: the text with the stand-ins, and how often each was put in. No line
// is added or taken away
export function replacer(standins) {
  const rules = standins.map((s) => [new RegExp(pattern(s.word) + (s.call ? '\\s*\\(' + inside + '\\)' : ''), 'gi'), s.value]);
  return (text) => {
    const uses = rules.map(() => 0);
    const lines = text.split('\n').map((line) => code(line, (plain) => {
      rules.forEach(([what, value], n) => {
        plain = plain.replace(what, () => { uses[n]++; return value; });
      });
      return plain;
    }));
    return { text: lines.join('\n'), uses };
  };
}
