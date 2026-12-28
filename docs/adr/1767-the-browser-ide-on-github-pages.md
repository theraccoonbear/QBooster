# ADR-1767: The browser IDE is published on GitHub Pages, with its large files stored once and every version found by a hash

- **Status:** Accepted (in work: the deploy and the shared files are done, the page itself is not; #767)
- **Date:** 2026-12-28
- **Related:** #767, #708, #714, #407, #763; ADR-1066 (amended: the deploy), ADR-1550, ADR-1654, ADR-1711, ADR-1728, ADR-1731

## Context

The QB64-PE IDE compiled by QBooster runs in a page and builds programs there (ADR-1711, ADR-1731). It was kept off the Pages site for two reasons: the licence of the IDE's source was not settled (#708), and nobody had looked at what a compiler of 81 MB does to a site that is a git branch.

Measured on 2026-12-28:

- GitHub documents, for Pages: a published site of at most 1 GB, soft limits of 100 GB of traffic a month and 10 builds an hour, and 10 minutes for a deployment. For git: a warning over 50 MiB for a file, a refusal over 100 MiB.
- `gh-pages` held 1,097 MB of files, 906 MB of them previews of 49 closed pull requests. The clean-up of a closed pull request waits in the concurrency group of the deploys, and GitHub cancels a waiting job when another one arrives, unless the group has `queue: max` (#407).
- Pages sends `.wasm` as `application/wasm`, with gzip when the browser accepts it, and `cache-control: max-age=600` with everything. Whether it also compresses a file of 74 MB is not known.
- The compiler's module is 74.5 MB, 22.5 MB with `gzip -9`. The other 75 files that the builder downloads are 7.0 MB, 1.9 MB with gzip. The IDE's own module is 3.6 MB.

## Decision

### What may be published

The project decided on 2026-12-28 that the IDE, the in-page compiler (the pinned interim Clang and LLD package) and the prebuilt kit may be published on this repository's GitHub Pages site. QB64's own licence file places all parts of its distribution without a separate licence under MIT and lists none for the source of the IDE and the compiler. QB64-PE's main source file states MIT as its copyright value, and its licence file for the runtime is MIT with the Phoenix Edition team named. The conditions:

- The notices of QB64, QB64-PE and every third-party part of the page are published with it and linked from it.
- The help files (`internal/help`) are not published until their terms are known. The converters of `internal/support/converter` are left out too: one names another author and is "used by permission", which is not MIT, and a page cannot run them.
- Pages of this repository only: no release, package, container image or separate download. The workflow artifact that carries the site to the deploy job may hold the page.
- No upstream source file is committed.

### Layout

```
apps/ide/index.html          names one version in <meta name="ide-version">
ide/v/VERSION/               one version: module, data, scripts, files.json, notices
ide/files/SHA256.gz          each file the builder downloads, once
pr-N/apps/ide/index.html     a preview names a version in the same ide/ of the root
```

- A file in `ide/files` is named by the SHA-256 of its unpacked content. A version is named by the SHA-256 of the list of its files with their sums. So a name never changes its content, and only `index.html` changes in place.
- **One copy.** A deploy adds only names that are not there. The compiler is stored again when its version changes, and at no other time.
- **No mixing.** A cached `index.html` leads to the whole older version. A version stays for two days after `main`'s page has left it, for tabs that are open and have not downloaded the compiler yet.
- **Compressed by us**, not left to the server: git's limits then hold with room, the site is 57 MB smaller, and the size shown before a download is the real one.

### The deploy

`scripts/pages-deploy.sh` replaces the action `peaceiris/actions-gh-pages`, which can neither share files between the site and a preview nor remove anything.

- It makes one commit on top of the branch and pushes it without force. When another push came first, it starts again from that. History is never rewritten.
- It fetches commits and directories, not files: 0.5 MB in 2 s for the 596 commits of 2026-12-28.
- It computes the name of everything in `ide/` from the content and stops when one does not fit. A preview changes nothing outside `pr-N/` but to add to `ide/`. So a pull request cannot change what `main`'s page loads.
- `main`'s deploy also removes the versions and files that no page names any more, and the previews of pull requests that are not open.
- The jobs that push the branch have `queue: max`, so that a waiting one is not cancelled.

### The builder

An entry of `files.json` can have `url` and `packed` (`scripts/web-pack.mjs` writes them). The Builder (`tools/web-run/build.mjs`) then downloads that address, unpacks it with `DecompressionStream` and checks the sum of the unpacked bytes. A server that names the compression in a header, so that the browser has unpacked the file already, does no harm. The browser is asked to use a kept copy whatever its age; one that turns out damaged is asked for again, once.

## Growth

| | History of the branch | Published site |
|---|---|---|
| First deploy | about 25 MB | about 28 MB |
| A deploy with another IDE, runtime or translator | about 1.2 MB | 4 MB as long as that version is kept |
| A deploy with another compiler | about 22.5 MB | 22.5 MB, and the old one goes with the last version that needs it |
| Any other deploy, and a preview of a version that is there | nothing | nothing |

What was once added stays in the history. A first visit with a Run downloads about 26 MB, so 100 GB is about 3,800 such visits a month.

## Alternatives

- **One directory for each version of the whole page.** Simple, but each change of the runtime adds the compiler again, or the kit when only the compiler has a directory of its own.
- **Files under the preview's own `pr-N/`.** 25 MB for each preview, in the site and, for each new compression, in the history.
- **A release or another host for the compiler.** Outside the decision.
- **`actions/deploy-pages`**, which has no branch. Needs another repository setting, and each deploy would have to put together `main` and every preview from artifacts that expire (ADR-1066).

## Evidence

- `scripts/pages-deploy-test.sh` (`make test`): on local repositories, everything under "The deploy", with a push that comes first, a list of pull requests that cannot be had, and each refusal.
- `scripts/web-run-test.sh packed` (CI job `web-run`): a build from shared files; a file that is damaged, cut short, longer, another one, missing, damaged only the first time, and already unpacked.
