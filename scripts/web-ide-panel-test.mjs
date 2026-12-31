// The box of tools/web-ide/panel.mjs, which a build, a check of the program, a load of the IDE's source and messages share:
// none of the first three loses a message, and what runs has its Stop. With a stand-in for the document; what needs a browser is in
// scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-panel-test.mjs
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
import { cpSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';

let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  if (got !== want) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
}

// the panel as it lies in the page, beside run/ with a stand-in for the frame of a program
mkdirSync('build', { recursive: true });
const dir = mkdtempSync(resolve('build') + '/web-ide-panel-test.');
process.on('exit', () => rmSync(dir, { recursive: true, force: true }));
cpSync('tools/web-ide/panel.mjs', dir + '/web-ide/panel.mjs');
mkdirSync(dir + '/run');
writeFileSync(dir + '/run/frame.mjs', 'export class ProgramFrame { constructor(element, program, on) { frames.push(on); } close() {} focus() { globalThis.focused = this; } }\nexport function keepVisible() {}\n');
globalThis.window = { on: {}, addEventListener(type, fn) { this.on[type] = fn; } };
globalThis.frames = [];
let clock = 0;
const real = performance.now.bind(performance);
performance.now = () => real() + clock;
globalThis.requestAnimationFrame = (fn) => setTimeout(fn, 1);
const { Panel } = await import(dir + '/web-ide/panel.mjs');

function page() {
  const elements = new Map();
  const element = (id) => ({ id, textContent: '', hidden: id === 'ide-box', on: {}, style: {}, addEventListener(type, fn) { this.on[type] = fn; }, blur() {}, focus() {}, append() {} });
  globalThis.document = {
    head: element('head'),
    body: { insertAdjacentHTML() {} },
    createElement: element,
    getElementById: (id) => elements.get(id) ?? elements.set(id, element(id)).get(id),
    addEventListener() {},
  };
  const at = document.getElementById, stopped = [];
  const panel = new Panel((what) => stopped.push(what));
  return {
    panel, stopped,
    press: () => at('ide-button').on.click(),
    stop: () => at('ide-stop').on.click(),
    later: (ms) => { clock += ms; },
    bar: () => at('ide-stop').textContent + '|' + at('ide-state').textContent,
    // the message, how far it is, and the button
    box: () => (at('ide-box').hidden ? 'no box' : [at('ide-text').textContent, at('ide-status').textContent, at('ide-button').textContent].join('|')),
  };
}
const long = () => new Promise((done) => setTimeout(done, 550));

const tests = {
  'a key or a click in the IDE inside counts once, and one on the page not at all'({ panel, stop }) {
    panel.run({ shell: 'x' }, {});
    const ide = frames.at(-1);
    check('none yet', panel.pressed(), false);
    ide.pressed();
    check('one', [panel.pressed(), panel.pressed()].join(), 'true,false');
    for (const type of ['pointerdown', 'keydown']) {
      ide.pressed();
      window.on[type]();
      check('before ' + type + ' on the page', panel.pressed(), false);
    }
    const done = panel.buildingInside(() => {});
    ide.pressed();
    done();
    check('in a build', panel.pressed(), false);
    panel.runInside({});
    ide.pressed();
    stop();
    check('while a program is over it', panel.pressed(), false);
    ide.pressed();
    check('after it', panel.pressed(), true);
  },

  'the second press of a double click on Stop does not end the IDE inside'({ panel, stop, later, bar }) {
    const IDE = 'Stop|The IDE that you have built is running. Stop ends the IDE inside, with all that you typed in it.';
    panel.run({ shell: 'x' }, { started() {} });
    frames.at(-1).started();
    panel.runInside({});
    stop();
    later(300);
    globalThis.focused = null;
    stop();
    check('after a program', bar(), IDE);
    check('the focus', globalThis.focused !== null, true);
    later(1000);
    const done = panel.buildingInside(() => done());
    stop();
    later(300);
    stop();
    check('after a build', bar(), IDE);
    later(1000);
    stop();
    check('a press later', document.getElementById('ide-program').hidden, true);
  },

  'a refusal is no longer in the bar after the next start'({ panel, stop, bar }) {
    panel.run({ shell: 'x' }, {});
    panel.say('Not started.');
    check('the refusal', bar(), 'Stop|Not started. Stop ends the IDE inside, with all that you typed in it.');
    panel.runInside({});
    stop();
    check('after a program', bar(), 'Stop|The IDE that you have built is running. Stop ends the IDE inside, with all that you typed in it.');
  },

  'a message that comes while a program inside runs waits until the IDE inside is closed'({ panel, box, stop, later, bar }) {
    panel.run({ shell: 'x' }, {});
    const done = panel.buildingInside(() => {});
    panel.tell('from the page');
    check('the build inside', box() + '; ' + bar(), 'no box; Stop|The IDE inside builds your program. Stop ends only the build.');
    done();
    panel.runInside({});
    check('the program inside', box(), 'no box');
    stop();
    later(1000);
    check('the IDE inside', box() + '; ' + bar(), 'no box; Stop|The IDE that you have built is running. Stop ends the IDE inside, with all that you typed in it.');
    stop();
    check('after it', box(), 'from the page||Close');
  },

  'a message that is open when a load begins comes back after it'({ panel, box, press }) {
    panel.show('first\n\nwith a blank line');
    panel.loading('1 of 3');
    check('the load', box(), '|1 of 3|Stop');
    panel.loading('2 of 3');
    panel.tell('second');
    panel.loaded();
    check('after it', box(), 'first\n\nwith a blank line\nsecond||Close');
    press();
    check('after Close', box(), 'no box');
    panel.loading('1 of 1');
    panel.loaded();
    check('a message comes once', box(), 'no box');
  },

  'a message during a load waits, also behind a build'({ panel, box }) {
    panel.loading('1 of 3');
    panel.show('help');
    check('the load', box(), '|1 of 3|Stop');
    panel.building();
    check('the build', box(), '|Starting|Stop');
    panel.idle();
    check('after the build', box(), '|1 of 3|Stop');
    panel.loading('2 of 3');
    check('the next file', box(), '|2 of 3|Stop');
    panel.loaded();
    check('after the load', box(), 'help||Close');
  },

  async 'and behind a check of the program'({ panel, box }) {
    panel.loading('1 of 3');
    panel.show('help');
    panel.checking(true, 'a.bas', 1, false);
    await long();
    panel.checking(true, 'a.bas', 1000, false);
    check('the check', box(), '|The IDE checks the program, first time of two: a.bas, line 1,000|Stop');
    panel.loading('2 of 3');
    check('a file during the check', box(), '|The IDE checks the program, first time of two: a.bas, line 1,000|Stop');
    panel.checked();
    check('after the check', box(), '|2 of 3|Stop');
    panel.loaded();
    check('after the load', box(), 'help||Close');
  },

  'the reason of a build that fails during a load'({ panel, box }) {
    panel.loading('1 of 3');
    panel.building();
    panel.idle();
    panel.tell('no memory');
    check('after the build', box(), '|1 of 3|Stop');
    panel.loading('2 of 3');
    panel.failed('make', new Error('x'));
    panel.loaded();
    check('after the load', box(), 'no memory\nThis page failed at a command of the IDE: make\nError x||Close');
  },

  'a message that is open when a build begins comes back after it'({ panel, box, press, stopped }) {
    panel.tell('open');
    panel.building();
    check('the build', box(), '|Starting|Stop');
    panel.tell('told in the build');
    check('still the build', box(), '|Starting|Stop');
    panel.idle();
    check('after the build', box(), 'open\ntold in the build||Close');
    panel.building();
    press();
    check('Stop', stopped.join(), 'build');
    panel.idle();
    check('after Stop', box(), 'open\ntold in the build||Close');
    press();
    check('after Close', box(), 'no box');
    panel.building();
    panel.idle();
    check('what was closed stays away', box(), 'no box');
  },

  'the reason of a failed build is there until the next build, beside a message that was open'({ panel, box }) {
    panel.tell('open');
    for (const reason of ['no memory\n', 'no connection\n']) {
      panel.building();
      panel.idle();
      panel.tell(reason, true);
      check('after the build', box(), 'open\n' + reason + '||Close');
    }
    panel.building();
    panel.idle();
    check('after a good one', box(), 'open||Close');
    panel.show('the log', true);
    check('the log of the compiler', box(), 'the log||Close');
    panel.building();
    panel.idle();
    check('after the next build', box(), 'no box');
  },

  async 'a check of the program that takes long'({ panel, box, press, stopped }) {
    panel.tell('no memory', true);
    panel.tell('open');
    panel.checking(true, 'a.bas', 1, false);
    check('a short one leaves the box', box(), 'no memory\nopen||Close');
    await long();
    panel.checking(true, 'a.bas', 1000, false);
    panel.tell('told in the check');
    check('the check', box(), '|The IDE checks the program, first time of two: a.bas, line 1,000|Stop');
    press();
    check('Stop', stopped.join(), 'check');
    panel.checked();
    check('after the check', box(), 'open\ntold in the check||Close');
  },

  async 'the message that was open comes before one that waited, also with a load'({ panel, box }) {
    panel.tell('open');
    panel.checking(true, 'a.bas', 1, false);
    await long();
    panel.checking(true, 'a.bas', 1000, false);
    panel.tell('waits for the check');
    panel.loading('1 of 3');
    panel.checked();
    check('the load', box(), '|1 of 3|Stop');
    panel.loaded();
    check('after the load', box(), 'open\nwaits for the check||Close');
  },

  'the page itself fails during a build'({ panel, box, press, stopped }) {
    for (const load of [false, true]) {
      if (load)
        panel.loading('1 of 3');
      panel.building();
      panel.failed('Open from this device', new Error('x'));
      check('the build goes on', box(), '|Starting|Stop');
      press();
      check('Stop', stopped.pop(), 'build');
      panel.idle();
      panel.loaded();
      check('after it', box(), 'This page failed at a command of the IDE: Open from this device\nError x||Close');
      press();
    }
  },

  async 'no message over a program, and all of them after it'({ panel, box, stop }) {
    panel.tell('open');
    const end = panel.run({}, {});
    check('over the program', box(), 'no box');
    panel.tell('told in it');
    check('nor a new one', box(), 'no box');
    panel.loading('1 of 3');
    check('a load has its Stop', box(), '|1 of 3|Stop');
    panel.loaded();
    check('after the load', box(), 'no box');
    stop();
    check('after the program', box(), 'open\ntold in it||Close');
    check('its status', await end, 0);
  },

  'the same message once'({ panel, box }) {
    for (let n = 0; n < 3; n++) {
      panel.unknown('nm x.o');
      panel.building();
      panel.unknown('nm x.o');
      panel.idle();
      check('after a build', box(), 'The IDE asked for a command that this page does not have: nm x.o||Close');
    }
  },

  async 'a message while the IDE opens a file'({ panel, box, press }) {
    panel.tell('open');
    await panel.opening('a.bas');
    check('meanwhile', box(), 'open|Opening a.bas|Close');
    panel.opened();
    check('after it', box(), 'open||Close');
    press();
    await panel.opening('a.bas');
    check('without a message', box(), '|Opening a.bas|Close');
    panel.opened();
    check('and after it', box(), 'no box');
  },

  async 'a message in place of the others takes none that wait'({ panel, box }) {
    panel.tell('open');
    panel.show('help');
    check('when nothing runs', box(), 'help||Close');
    panel.building();
    panel.show('in the build');
    panel.idle();
    panel.checking(true, 'a.bas', 1, false);
    await long();
    panel.checking(true, 'a.bas', 1000, false);
    panel.show('in the check');
    panel.checked();
    panel.loading('1 of 3');
    panel.show('in the load');
    panel.loaded();
    check('after a build, a check and a load', box(), 'help\nin the build\nin the check\nin the load||Close');
  },

  'a command that nothing serves, during a build'({ panel, box, press, stopped }) {
    for (const load of [false, true]) {
      if (load)
        panel.loading('1 of 3');
      panel.building();
      panel.unknown('nm x.o');
      check('the build goes on', box(), '|Starting|Stop');
      press();
      check('Stop', stopped.pop(), 'build');
      panel.idle();
      panel.loaded();
      check('after it', box(), 'The IDE asked for a command that this page does not have: nm x.o||Close');
      press();
    }
  },

  'Stop is that of what the box shows'({ panel, press, stopped }) {
    panel.loading('1 of 3');
    press();
    panel.building();
    press();
    panel.idle();
    press();
    check('stopped', stopped.join(), 'load,build,load');
  },

  'a load that ends during a build'({ panel, box }) {
    panel.loading('1 of 3');
    panel.show('help');
    panel.building();
    panel.loaded();
    check('the build goes on', box(), '|Starting|Stop');
    panel.idle();
    check('after it', box(), 'help||Close');
  },

  'a message that is no longer true'({ panel, box }) {
    panel.show('not loaded');
    panel.tell('other');
    panel.withdraw('not loaded');
    check('the open box', box(), 'other||Close');
    panel.withdraw('other');
    check('the only one', box(), 'no box');
    panel.tell('other');
    panel.loading('1 of 3');
    panel.tell('not loaded');
    panel.withdraw('not loaded');
    panel.loaded();
    check('after the load', box(), 'other||Close');
  },
};

for (name of Object.keys(tests))
  try {
    await tests[name](page());
  } catch (e) {
    check('no exception', e.stack, '');
  }
console.log(`web-ide-panel-test: ${checks} checks, ${failures} failed`);
process.exit(failures ? 1 : 0);
