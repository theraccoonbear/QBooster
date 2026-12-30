// Tests of scripts/web-bidi.mjs with a stand-in for Firefox that goes away: a command that waits must fail and say
// why, not wait for ever. Run by scripts/web-firefox-test.sh.
//
// usage: node scripts/web-bidi-test.mjs
import { createHash } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { join, resolve } from 'node:path';
import { Browser } from './web-bidi.mjs';

// The stand-in answers the two commands of the start; at the next one it does what mode says
function standIn(mode) {
  if (mode === 'exits') {
    console.error('no display');
    process.exit(3);
  }
  let commands = 0;
  const server = createServer().on('upgrade', (req, socket) => {
    const accept = createHash('sha1').update(req.headers['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64');
    socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ' + accept + '\r\n\r\n');
    socket.on('error', () => {});
    // one short masked text a time, as the driver waits for each answer
    socket.on('data', (d) => {
      if ((d[0] & 15) !== 1)
        return;
      const long = (d[1] & 127) === 126, size = long ? d.readUInt16BE(2) : d[1] & 127, from = long ? 8 : 6;
      const { id } = JSON.parse(d.subarray(from, from + size).map((c, i) => c ^ d[from - 4 + i % 4]).toString());
      if (mode === 'mute')
        return;
      if (++commands > 2)
        return mode === 'dies' ? process.exit(4) : socket.destroy();
      const text = JSON.stringify({ type: 'success', id, result: { capabilities: { browserVersion: '0' } } });
      socket.write(Buffer.concat([Buffer.from([0x81, text.length]), Buffer.from(text)]));
    });
  });
  server.listen(0, '127.0.0.1', () => console.error('WebDriver BiDi listening on ws://127.0.0.1:' + server.address().port));
}

if (process.argv[2] === 'stand-in') {
  standIn(process.argv[3]);
} else {
  let failed = 0;
  mkdirSync('build', { recursive: true });
  const dir = mkdtempSync(resolve('build/web-bidi-test.'));
  for (const [mode, want] of [['exits', /exited \(3\):\nno display/], ['mute', /did not start/], ['dies', /exited \(4\)|closed the connection/], ['closes', /closed the connection/]]) {
    const firefox = join(dir, mode);
    writeFileSync(firefox, `#!/bin/sh\nexec '${process.execPath}' '${resolve(process.argv[1])}' stand-in ${mode}\n`);
    chmodSync(firefox, 0o755);
    let browser, said = 'nothing in 10 s';
    const act = async () => {
      browser = await Browser.launch(firefox, { limit: mode === 'mute' ? 1500 : 8000 });
      await browser.send('browsingContext.getTree');
    };
    await Promise.race([act().then(() => { said = 'an answer'; }, (e) => { said = e.message; }), new Promise((done) => setTimeout(done, 10000))]);
    // and every later command
    const later = browser ? await Promise.race([browser.send('session.status').then(() => 'an answer', (e) => e.message), new Promise((done) => setTimeout(done, 2000, 'nothing'))]) : said;
    await browser?.close();
    const good = want.test(said) && want.test(later) && !(browser && existsSync(browser.dir));
    console.log(`${good ? 'ok  ' : 'FAIL'} Firefox ${mode}${good ? '' : ': ' + said + ' / ' + later}`);
    failed += !good;
  }
  rmSync(dir, { recursive: true });
  console.log('web-bidi-test: ' + (failed ? failed + ' failed' : 'ok'));
  process.exit(failed ? 1 : 0);
}
