// temporary: node web-mutant.mjs FILE REGEX TEXT
import { readFileSync, writeFileSync } from 'node:fs';
const [file, regex, text] = process.argv.slice(2), was = readFileSync(file, 'utf8');
let n = 0;
writeFileSync(file, was.replace(new RegExp(regex, 'g'), (...m) => { n++; return text.replace(/\$(\d)/g, (all, i) => m[i]); }));
console.log(`mutant: ${n} places in ${file.split('/').pop()}`);
