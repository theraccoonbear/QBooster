// Fetches the pages of the IDE's help from its wiki, each when a person opens it (docs/adr/1770-*.md). The IDE asks for
// one with curl, for which shell.mjs calls this; it reads the text out of the answer and keeps it itself. FS is the IDE's
// file system. scripts/web-ide-help-test.mjs tests it without a browser.
//
//   const help = new Help(panel);
//   help.asks(renewing, wiki);     // before each page: whether the IDE renews its pages, and its wiki's address
//   help.page(address, file);      // a promise of curl's exit status; null for an address that is not of the wiki

const REASONS = { TimeoutError: 'no answer came in time', TypeError: 'the connection failed, or the wiki does not let this page read it' };

// The address when it is one under the wiki's, else null. The IDE itself asks with https, whatever its setting says
export function under(wiki, address) {
  try {
    const at = new URL(address), root = new URL(wiki.replace(/^http:/i, 'https:').replace(/\/*$/, '/'));
    return at.protocol === 'https:' && at.origin === root.origin && at.pathname.startsWith(root.pathname) && !at.username && !at.password ? at : null;
  } catch {
    return null;
  }
}

export class Help {
  #panel;
  #limit;
  #wiki = '';
  #renewing = false;
  #until = 0;
  #last = -Infinity;

  constructor(panel, limit = 15000) {
    this.#panel = panel;
    this.#limit = limit;
  }

  asks(renewing, wiki) {
    this.#renewing = renewing;
    this.#wiki = wiki;
  }

  page(address, file) {
    const from = under(this.#wiki, address);
    return from && this.#fetch(from.href, file);
  }

  async #fetch(address, file) {
    if (this.#renewing) {
      this.#panel.show(`Update All Pages would ask the wiki for all of its pages, so it does nothing here. Each help page comes from the wiki when you open it: ${this.#wiki}`);
      return 1;
    }
    // Opening a page can need more than one, one after the other: they have the time limit together
    if (performance.now() - this.#last > 1000)
      this.#until = performance.now() + this.#limit;
    try {
      // as curl without -L: another address that the server names is not followed
      const answer = await fetch(address, { credentials: 'omit', referrerPolicy: 'no-referrer', redirect: 'error', signal: AbortSignal.timeout(Math.max(0, Math.round(this.#until - performance.now()))) });
      if (!answer.ok)
        throw new Error('the server answered ' + answer.status);
      const data = new Uint8Array(await answer.arrayBuffer());
      FS.mkdirTree(file.replace(/\/[^/]*$/, ''));
      FS.writeFile(file, data);
      return 0;
    } catch (e) {
      this.#panel.show(`The help page could not be fetched from the wiki: ${REASONS[e.name] ?? e.message}.\nThe help is also on the web: ${this.#wiki}`);
      return 1;
    } finally {
      this.#last = performance.now();
    }
  }
}
