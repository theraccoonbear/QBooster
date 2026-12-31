// The page's side of Run in an IDE that was built from its own source and runs in a frame (docs/adr/1930-*.md): builds the
// program that this IDE hands over and shows it in a frame of its own. The frame's side is inside() in commands.mjs.
//
//   const inside = new Inside(builder, panel, { missing, own });
//   inside.ask(request, answer);    // a request of the frame; answer(it) is called once, or never
//
// missing: why Run does not work in that IDE, '' when it does; own(files): whether a build is of the IDE itself.
//
// The frame's program can be anything, so nothing here trusts a request. It is one of
//   { build: PATH, files: { PATH: bytes } }   build is one of files; '' when the IDE did not leave its text
//   { start: NUMBER, args: [text] }           the number of the last program built for it
// Anything else is dropped without an answer, and so is a request while another one is under way. The answers are
//   { status, text, program, error, again }   text for the log; program, its number; or error, { line, what }, or null, and
//                                             again, whether the same text may give a program the next time
//   { status }                                the exit status, when the program has ended or was stopped
// Nothing of a request is written to a file of the page.
import { firstError } from './commands.mjs';

export const MOST = { files: 64, bytes: 4e6, args: 100, text: 10000, path: 1000 };
const NESTED = 'An IDE inside the IDE inside is not built. Build it in the outer IDE.';
const KEY = 'was not started: the page starts one only just after a key or a click, and yours was too long ago. Press F5 once more, and it starts at once.';

// absolute, without . and ..
const plain = (path) => /^(\/(?!\.\.?(\/|$))[^/\0]+)+$/.test(path);
// where the Builder's tools have files of their own
const taken = (path) => /^\/(out|kit|clang|w|dev|proc)\//.test(path);

// The request in one of its two forms, with copies of the files, or null. A build that has the form and is refused has why
export function form(request) {
  if (typeof request?.build === 'string') {
    const { build, files } = request;
    if (typeof files !== 'object' || files === null)
      return null;
    const all = Object.entries(files);
    if (!all.every(([path, data]) => plain(path) && data instanceof Uint8Array) || (build ? !Object.hasOwn(files, build) : all.length))
      return null;
    if (all.length > MOST.files || all.reduce((sum, [, data]) => sum + data.length, 0) > MOST.bytes)
      return { build, why: `This program is too large for the IDE inside: at most ${MOST.files} files and ${MOST.bytes / 1e6} MB together. Run it in the outer IDE.` };
    const [bad] = all.map(([path]) => path).filter((path) => taken(path) || path.length > MOST.path);
    if (bad)
      return { build, why: `The page cannot build a program with a file at ${bad.slice(0, 100)}. Save it in another folder.` };
    // the program first, as sources() has it
    return { build, files: Object.fromEntries(all.sort(([a], [b]) => (b === build) - (a === build)).map(([path, data]) => [path, data.slice()])) };
  }
  if (Number.isSafeInteger(request?.start)) {
    const { start, args } = request;
    return Array.isArray(args) && args.length <= MOST.args && args.every((a) => typeof a === 'string' && a.length <= MOST.text) ? { start, args: args.slice() } : null;
  }
  return null;
}

export class Inside {
  #builder;
  #panel;
  #missing;
  #own;
  #busy = false;
  #built = null;     // the last program: { number, wasm, glue, fresh }, fresh until it was started once
  #count = 0;

  constructor(builder, panel, { missing, own }) {
    this.#builder = builder;
    this.#panel = panel;
    this.#missing = missing;
    this.#own = own;
    // for the tests: how many programs were built and started, and what the Builder says of the last
    this.state = { built: 0, started: 0, last: null };
  }

  async ask(request, answer) {
    const asked = this.#busy ? null : form(request);
    if (!asked)
      return;
    this.#busy = true;
    try {
      answer(await (asked.build === undefined ? this.#start(asked) : this.#build(asked)));
    } catch (e) {
      console.error(e);
      this.#panel.say('This page failed at a request of the IDE inside: ' + (e?.message ?? e) + '.');
      answer({ status: 2, text: '', error: null, again: true });
    } finally {
      this.#busy = false;
    }
  }

  #refused(text, again) {
    this.#panel.say(text);
    return { status: 2, text: text + '\n', error: null, again };
  }

  async #build({ build: main, files, why }) {
    if (this.#missing || !main)
      return this.#refused(this.#missing || 'The IDE inside did not hand over its program.', false);
    if (why)
      return this.#refused(why, false);
    if (this.#own(files))
      return this.#refused(NESTED, false);
    if (!navigator.userActivation?.isActive)
      return this.#refused('The build ' + KEY, true);
    const done = this.#panel.buildingInside(() => this.#builder.cancel());
    try {
      const { wasm, glue, ...last } = await this.#builder.build(main, files, { keep: false });
      this.#built = { number: ++this.#count, wasm, glue, fresh: true };
      this.state.built++;
      this.state.last = last;
      done('');
      return { status: 0, text: 'Built.\n', program: this.#count, error: null, again: false };
    } catch (e) {
      // not a BuildError
      if (!e.kind) {
        done('');
        throw e;
      }
      // the IDE shows the program's own errors
      done(e.kind === 'program' || e.kind === 'stopped' ? '' : e.message);
      return {
        status: 2, text: e.message + (e.text ? '\n\n' + e.text : '') + '\n',
        error: e.kind === 'program' ? firstError(e.text, main, files[main]) : null, again: !['program', 'c', 'link'].includes(e.kind),
      };
    }
  }

  async #start({ start, args }) {
    const built = this.#built;
    if (built?.number !== start)
      return { status: -1 };
    if (!built.fresh && !navigator.userActivation?.isActive)
      return { status: this.#refused('The program ' + KEY, false).status };
    built.fresh = false;
    this.state.started++;
    // the frame takes the module with it, and the IDE can start the program again
    return { status: await this.#panel.runInside({ wasm: built.wasm.slice(), glue: built.glue, args }) };
  }
}
