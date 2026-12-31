// The box of tools/web-ide/panel.mjs, which a build, a check of the program, a load of the IDE's source and messages share:
// a load loses no message, and what runs has its Stop. With a stand-in for the document; what needs a browser is in
// scripts/web-ide-test.mjs.
//
// usage: node scripts/web-ide-panel-test.mjs
// Run by scripts/web-ide-unsaved-test.sh; exits 1 when a check fails.
import { cpSync, mkdirSync, mkdtempSync, rmSync } from 'node:fs';
import { resolve } from 'node:path';

let checks = 0, failures = 0, name = '';
function check(what, got, want) {
  checks++;
  if (got !== want) {
    failures++;
    console.log(`FAIL ${name}: ${what}: ${JSON.stringify(got)}, not ${JSON.stringify(want)}`);
  }
}

// the panel as it lies in the page, beside run/
mkdirSync('build', { recursive: true });
const dir = mkdtempSync(resolve('build') + '/web-ide-panel-test.');
process.on('exit', () => rmSync(dir, { recursive: true, force: true }));
cpSync('tools/web-ide/panel.mjs', dir + '/web-ide/panel.mjs');
cpSync('tools/web-run/frame.mjs', dir + '/run/frame.mjs');
globalThis.window = {};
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
    // the message, how far it is, and the button
    box: () => (at('ide-box').hidden ? 'no box' : [at('ide-text').textContent, at('ide-status').textContent, at('ide-button').textContent].join('|')),
  };
}
const long = () => new Promise((done) => setTimeout(done, 550));

const tests = {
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

  async 'the message that was open comes before one that waited'({ panel, box }) {
    panel.checking(true, 'a.bas', 1, false);
    await long();
    panel.checking(true, 'a.bas', 1000, false);
    panel.tell('waits for the check');
    panel.show('open');
    panel.loading('1 of 3');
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
