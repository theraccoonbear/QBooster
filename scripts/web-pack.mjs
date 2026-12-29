// Moves the files that a page's builder downloads to a directory that several pages share, each compressed
// and under the SHA-256 of its content (docs/adr/1767-*.md).
//
// usage: node scripts/web-pack.mjs PAGE FILES URL
//   PAGE    a directory with a files.json: { files: { PATH: { size, sha256 } } }
//   FILES   gets SHA256.gz for each of them; a file that is there is left alone
//   URL     FILES, as seen from PAGE, with a slash at the end
//
// The files leave PAGE, and their entries in files.json get url and packed, the compressed size. A file that
// is not what files.json says ends it with status 1.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { gzipSync } from 'node:zlib';

const [page, files, url, more] = process.argv.slice(2);
if (!url?.endsWith('/') || more !== undefined) {
  console.error('usage: node scripts/web-pack.mjs PAGE FILES URL/');
  process.exit(2);
}
const list = JSON.parse(readFileSync(join(page, 'files.json'), 'utf8'));
mkdirSync(files, { recursive: true });
let total = 0;
for (const [path, f] of Object.entries(list.files)) {
  const data = readFileSync(join(page, path)), name = f.sha256 + '.gz', to = join(files, name);
  if (data.length !== f.size || createHash('sha256').update(data).digest('hex') !== f.sha256) {
    console.error(`web-pack: ${path} is not the file of files.json`);
    process.exit(1);
  }
  if (!existsSync(to))
    writeFileSync(to, gzipSync(data, { level: 9 }));
  Object.assign(f, { url: url + name, packed: statSync(to).size });
  total += f.packed;
}
for (const path of Object.keys(list.files))
  rmSync(join(page, path));
writeFileSync(join(page, 'files.json'), JSON.stringify(list, null, 2) + '\n');
console.log(`web-pack: ${Object.keys(list.files).length} files, ${total} bytes compressed`);
