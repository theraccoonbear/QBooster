// The sound of runtime/tests/browser/sound_voices.bas in the page (docs/adr/1622-*.md): web-test.mjs --check sound.
// A worklet beside the page's output records the frames that are heard, on the audio thread, so a program
// that gives the page no turn is recorded too.
import { until } from './web-cdp.mjs';

const RECORDER = `registerProcessor('heard', class extends AudioWorkletProcessor {
  process(inputs) { const c = inputs[0];
    if (c.length && c.some((x) => x.some((v) => v !== 0)))
      this.port.postMessage([currentFrame, c[0].slice(), (c[1] ?? c[0]).slice()]);
    return true; } });`;

export const SOUND_HOOK = `(() => {
  const connect = AudioNode.prototype.connect;
  window.__sound = { made: 0, ended: 0, heard: [], node: null,
    async record(a) { await a.audioWorklet.addModule(URL.createObjectURL(new Blob([${JSON.stringify(RECORDER)}], { type: 'text/javascript' })));
      this.context = a;
      const n = new AudioWorkletNode(a, 'heard', { channelCount: 2, channelCountMode: 'explicit' });
      n.port.onmessage = (e) => this.heard.push(e.data);
      connect.call(n, a.destination);
      this.node = n; } };
  AudioNode.prototype.connect = function (to, ...more) {
    if (__sound.node && to === this.context.destination) {
      __sound.made++;
      this.addEventListener('ended', () => __sound.ended++);
      connect.call(this, __sound.node);
    }
    return connect.call(this, to, ...more); };
})()`;

export async function sound(page, { say, fail }) {
  const go = (name) => page.eval(`Module.qbrtFS.writeFile('/tmp/${name}', '')`);
  const quiet = () => page.eval('Module.qbrtState().audio.currentTime > Module.qbrtState().audioEnd + 0.2');
  // what was heard: the first and the last frame of each side
  const heard = () => page.eval(`(() => { const r = { left: null, right: null, rate: __sound.context.sampleRate };
    const put = (k, f) => { r[k] ??= [f, f]; r[k][1] = f; };
    for (const [at, l, r2] of __sound.heard) for (let i = 0; i < l.length; i++) {
      if (Math.abs(l[i]) > 1e-4) put('left', at + i); if (Math.abs(r2[i]) > 1e-4) put('right', at + i); }
    __sound.heard = []; return r; })()`);
  await page.eval('__sound.record(Module.qbrtState().audio)', { awaitPromise: true });
  await until('the recorder', () => page.eval('!!__sound.node'));

  await go('go');
  await until('two sounds to end', async () => (await page.eval('Module.qbrtState().audioEnd > 0')) && quiet());
  const two = await heard();
  if (!two.left || !two.right || two.left[0] !== two.right[0])
    fail(`two voices of one RESUME start at the frames ${two.left?.[0]} and ${two.right?.[0]}`);

  await go('go2');
  await until('the program to compute and the tune to end', async () => (await page.eval('qbrtPage.output')).includes('computed') && quiet(), 60000);
  const tune = await heard(), s = (a) => a && (a[1] - a[0]) / tune.rate;
  const length = s(tune.left), after = tune.right && (tune.right[0] - tune.left[0]) / tune.rate;
  if (!(length > 1.8 && length < 2.05))
    fail(`the tune of 2 s, played while the program computes, takes ${length} s`);
  if (!(s(tune.right) > 0.45 && s(tune.right) < 0.55 && after > 0.02 && after < 1.4))
    fail(`the second voice is heard for ${s(tune.right)} s, ${after} s into the tune`);

  const before = await page.eval('__sound.made - __sound.ended');
  await go('go3');
  await until('4000 sounds', async () => (await page.eval('qbrtPage.output')).includes('many'), 60000);
  const many = await page.eval(`({ waiting: Module.qbrtState().audioWaiting.map((w) => w ? w.length : 0), made: __sound.made,
    ahead: Module.qbrtState().audioEnd - Module.qbrtState().audio.currentTime })`);
  if (many.waiting.some((n) => n > 14) || !(many.ahead > 5))
    fail(`4000 short sounds leave ${many.waiting} sources waiting, ${many.ahead} s ahead`);
  if (before > 1)
    fail(`${before} sources are left from the sounds that have ended`);

  await page.eval('__sound.heard = []');
  await go('go4');
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`));
  await until('the sound to stop with the program', () => page.eval(`__sound.context.state === 'closed'`), 5000).catch(() => fail('the audio goes on after the end'));
  say(`voices together at one frame; a tune of ${length?.toFixed(2)} s while the program computed, a second voice ${after?.toFixed(2)} s into it; ` +
      `4000 short sounds in ${many.waiting.join(' + ')} waiting sources; silent after the end`);
}
