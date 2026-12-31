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
  // The audio clock goes on by several blocks of 128 frames at once, also between the page's reading of it and the start
  // that it reckons from that, so the time ahead is taken from the reading that the page had: read
  const clock = Object.getOwnPropertyDescriptor(BaseAudioContext.prototype, 'currentTime').get;
  Object.defineProperty(BaseAudioContext.prototype, 'currentTime', { configurable: true, get() { return __sound.read = clock.call(this); } });
  // every start is on a whole frame; late: ms that pass before the audio thread hears of one; first: of the first
  // block of 1024 frames, as the raw samples have, the s that it is given ahead, and those left when it is started;
  // pass: that one is held up until the clock is past its start
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (t, ...more) {
    const f = t * this.context.sampleRate;
    if (Math.abs(f - Math.round(f)) > 1e-3) __sound.between++;
    const first = this.buffer.length === 1024 && !__sound.first, held = first && __sound.pass, ahead = t - __sound.read;
    for (const end = performance.now() + (held ? 5000 : __sound.late); performance.now() < end && !(held && clock.call(this.context) > t););
    if (first) __sound.first = { ahead, left: t - clock.call(this.context) };
    return start.call(this, t, ...more); };
  window.__sound = { made: 0, ended: 0, heard: [], node: null, between: 0, late: 0, read: 0, first: null, pass: false,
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

// a browser whose currentTime does not move while a script runs, and in which the blocks of the 20 pairs take
// 20 ms each to make
export const STILL_CLOCK = `(() => {
  const p = BaseAudioContext.prototype, own = Object.getOwnPropertyDescriptor(p, 'currentTime').get, c = new MessageChannel();
  let t = null;
  c.port1.onmessage = () => { t = null; };
  Object.defineProperty(p, 'currentTime', { get() { if (t === null) { t = own.call(this); c.port2.postMessage(0); } return t; } });
  const make = p.createBuffer;
  let slow = 40;
  p.createBuffer = function (...a) { for (const end = performance.now() + 20; slow > 0 && performance.now() < end;); slow--; return make.apply(this, a); };
})();`;

// The sound outputs of a tab, by Chrome's own account: gives a function for the states of those that are there and
// not closed. Chrome tells of no output that goes with its page, but has no data of it then.
export async function outputs(page) {
  const all = new Map();
  page.on((m) => {
    if (m.method === 'WebAudio.contextCreated' || m.method === 'WebAudio.contextChanged')
      all.set(m.params.context.contextId, m.params.context.contextState);
  });
  await page.send('WebAudio.enable');
  return async () => {
    for (const contextId of [...all.keys()])
      await page.send('WebAudio.getRealtimeData', { contextId }).catch(() => all.delete(contextId));
    return [...all.values()].filter((state) => state !== 'closed').join();
  };
}

// runtime/tests/qbasic_sound.bas, built with --qbasic-sound: web-test.mjs --check qbasicsound (docs/adr/1914-*.md).
// The program compares its pace with the one measured; here its two tunes, of 6.35 s each without the last rest, are
// to be heard without a gap, though the program goes on beside them. The rests between notes are of .05 s at most.
export async function qbasicSound(page, { say, fail }) {
  const output = () => page.eval('qbrtPage.output');
  await page.eval('__sound.record(Module.qbrtState().audio)', { awaitPromise: true });
  await until('the recorder', () => page.eval('!!__sound.node'));
  await page.eval(`Module.qbrtFS.writeFile('/tmp/go', '')`);
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`), 60000);
  const said = (await output()).trim().split(/ *\n/), want = ['39 fit:-1', 'one more waits for the first to end:-1',
    'after an error the queue is empty:-1', 'and with SOUND WAIT:-1', 'ready',
    'title: steps too early: 0  a second late: 0  most entries that waited: 38', 'YOU WON: steps too early: 0  a second late: 0  most entries that waited: 38', 'after MF a SOUND waits for the queue:-1'];
  const paced = said.join('\n') === want.join('\n');
  if (!paced)
    fail(`the pace is not the one measured:\n${said.join('\n')}`);
  const tunes = await page.eval(`(() => { const r = [], rate = __sound.context.sampleRate;
    for (const [at, l] of __sound.heard) for (let i = 0; i < l.length; i++) if (Math.abs(l[i]) > 1e-4) {
      const t = (at + i) / rate, last = r[r.length - 1];
      if (last && t - last[1] < 0.08) last[1] = t; else r.push([t, t]); }
    return r.map(([a, b]) => b - a); })()`);
  if (tunes.length !== 2 || tunes.some((s) => Math.abs(s - 6.35) > 0.1))
    fail(`two tunes of 6.35 s are heard as pieces of ${tunes.map((s) => s.toFixed(2)).join(', ')} s`);
  if (paced)
    say(`the steps of two loops come as in the DOS build, beside tunes of ${tunes.map((s) => s.toFixed(2)).join(' and ')} s without a gap`);
}

export async function sound(page, { say, fail, begin, kind }) {
  const go = (name) => page.eval(`Module.qbrtFS.writeFile('/tmp/${name}', '')`);
  const quiet = () => page.eval('Module.qbrtState().audio.currentTime > Module.qbrtState().audioEnd + 0.2');
  // what was heard: the first and the last frame of each side since it was last silent for 0.5 s and the loudest
  // sample, and the frames at which it began after 0.05 s of silence
  const heard = () => page.eval(`(() => { const r = { left: null, right: null, starts: { left: [], right: [] }, rate: __sound.context.sampleRate };
    const put = (k, f, x) => { if (!r[k] || f > r[k][1] + r.rate / 20) r.starts[k].push(f);
      if (!r[k] || f > r[k][1] + r.rate / 2) r[k] = [f, f, 0]; r[k][1] = f; r[k][2] = Math.max(r[k][2], x); };
    for (const [at, l, r2] of __sound.heard) for (let i = 0; i < l.length; i++) { const x = Math.abs(l[i]), y = Math.abs(r2[i]);
      if (x > 1e-4) put('left', at + i, x); if (y > 1e-4) put('right', at + i, y); }
    __sound.heard = []; return r; })()`);
  const ms = (s) => (s * 1000).toFixed(2);
  await page.eval('__sound.record(Module.qbrtState().audio)', { awaitPromise: true });
  await until('the recorder', () => page.eval('!!__sound.node'));

  await go('go');
  await until('20 pairs of sounds to end', async () => (await page.eval('qbrtPage.output')).includes('together') && quiet());
  const { left, right } = (await heard()).starts, apart = left.map((f, i) => right[i] - f).filter((d) => d !== 0);
  if (left.length !== 20 || right.length !== 20 || apart.length)
    fail(`of 20 pairs of voices, ${left.length} are heard on the left and ${right.length} on the right, and ${apart.length} start apart, by ${apart} frames`);

  await go('go2');
  await until('the program to compute and the tune to end', async () => (await page.eval('qbrtPage.output')).includes('computed') && quiet(), 60000);
  const tune = await heard(), s = (a) => a && (a[1] - a[0]) / tune.rate;
  const length = s(tune.left), after = tune.right && (tune.right[0] - tune.left[0]) / tune.rate;
  if (!(length > 1.8 && length < 2.05))
    fail(`the tune of 2 s, played while the program computes, takes ${length} s`);
  if (!(s(tune.right) > 0.45 && s(tune.right) < 0.55 && after > 0.02 && after < 1.4))
    fail(`the second voice is heard for ${s(tune.right)} s, ${after} s into the tune`);

  // the page is held up between the two moments at which it reckons a start and starts: the first note begins late,
  // and the second is not to be heard over its end
  await page.eval('__sound.late = 20');
  await go('go5');
  await until('two notes one after the other to end', async () => (await page.eval('qbrtPage.output')).includes('followed') && quiet(), 60000);
  await page.eval('__sound.late = 0; __sound.first = null');
  const two = (await heard()).right, pair = s(two);
  if (!(pair > 0.9 && pair < 1.02))
    fail(`two notes of 0.5 s one after the other are heard for ${pair} s`);
  if (!(two?.[2] <= 1.001))
    fail(`of two notes one after the other, as loud as 1, a sample is ${two?.[2]}: they are heard together, or one goes on past its end`);
  // the first block of raw samples has time ahead, more than one step of the clock (a buffer of the device, in whole
  // blocks of 128 frames), and _SNDRAWLEN does not count it
  const step = await page.eval('(({ baseLatency, sampleRate }) => Math.ceil(baseLatency * sampleRate / 128) * 128 / sampleRate)(__sound.context)');
  const given = async (what) => {
    const first = await page.eval('__sound.first');
    if (!(first?.ahead > Math.max(0.005, step) && first.ahead < 0.02))
      fail(`${what} are started ${first?.ahead} s ahead, where the clock goes on by up to ${step} s at once`);
    return first;
  };
  await go('go6');
  await until('a block of raw samples to end', async () => /left.*\n/.test(await page.eval('qbrtPage.output')) && quiet(), 60000);
  const first = await given('the first raw samples'), rest = +/left *(-?\d+)/.exec(await page.eval('qbrtPage.output'))?.[1];
  if (!(rest >= 0 && rest <= 1024))
    fail(`_SNDRAWLEN has ${rest} of 1024 raw samples`);
  await heard();
  // held up beyond that, the first blocks begin late, and none is to be heard over the end of another
  await page.eval(`__sound.late = 20; __sound.first = null; __sound.pass = ${kind === 'own'}`);
  await go('go7');
  await until('the raw samples to end', async () => (await page.eval('qbrtPage.output')).includes('raw') && quiet(), 60000);
  await page.eval('__sound.late = 0; __sound.pass = false');
  const held = await given('raw samples in a page that is held up');
  if (kind === 'own' && !(held?.left < 0))
    fail(`the page was held up until ${held?.left} s before the start of the raw samples, not beyond it`);
  const raw = (await heard()).right, stream = s(raw);
  if (!(stream > 0.1 && stream < 1 && raw[2] > 0.99))
    fail(`raw samples of level 1 for 0.19 s are heard for ${stream} s, at ${raw?.[2]}`);
  else if (!(raw[2] <= 1.001))
    fail(`of raw samples of level 1, one is ${raw[2]}: two blocks are heard together`);

  const before = await page.eval('__sound.made - __sound.ended');
  await go('go3');
  await until('4000 sounds', async () => (await page.eval('qbrtPage.output')).includes('many'), 60000);
  const many = await page.eval(`({ waiting: Module.qbrtState().audioWaiting.map((w) => w ? w.length : 0), made: __sound.made,
    ahead: Module.qbrtState().audioEnd - Module.qbrtState().audio.currentTime })`);
  if (many.waiting.some((n) => n > 14) || !(many.ahead > 5))
    fail(`4000 short sounds leave ${many.waiting} sources waiting, ${many.ahead} s ahead`);
  if (before > 1)
    fail(`${before} sources are left from the sounds that have ended`);
  const between = await page.eval('__sound.between');
  if (between)
    fail(`${between} blocks start between two frames`);

  await page.eval('__sound.heard = []');
  await go('go4');
  await until('the program to end', () => page.eval(`qbrtPage.phase !== 'running'`));
  await until('the sound to stop with the program', () => page.eval(`__sound.context.state === 'closed'`), 5000).catch(() => fail('the audio goes on after the end'));
  // Loaded again there is no sound output until the user's gesture, which gives one that is heard; loaded again
  // while it plays, it is gone.
  if (kind === 'own') {
    const there = await outputs(page), ready = () => page.eval(`qbrtPage.phase === 'ready' && !Module.qbrtState().audio`).catch(() => false);
    const again = async () => { await page.send('Page.reload'); await until('the page without a sound output', async () => await ready() && await there() === ''); };
    await again();
    await begin(page);
    await page.eval('__sound.record(Module.qbrtState().audio)', { awaitPromise: true });
    await go('go');
    await until('sound after the gesture', () => page.eval('__sound.heard.length > 0'));
    const states = await there();
    if (states !== 'running')
      fail(`the sound outputs after a gesture: ${states || 'none'}`);
    await again();
  }
  say(`20 pairs of voices, each on one frame; a tune of ${length?.toFixed(2)} s while the program computed, a second voice ${after?.toFixed(2)} s into it; two notes in ${pair?.toFixed(2)} s; raw samples at ${raw?.[2].toFixed(2)}, ` +
      `the first ${ms(first?.ahead)} ms ahead (${ms(first?.left)} left at the start; held up: ${ms(held?.ahead)}, ${ms(held?.left)} left), where the clock goes on by up to ${ms(step)} ms at once; ` +
      `4000 short sounds in ${many.waiting.join(' + ')} waiting sources; silent after the end${kind === 'own' ? ' and a reload' : ''}`);
}
