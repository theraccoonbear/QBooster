# ADR-1767: The browser IDE is published on GitHub Pages, with its large files stored once and every version found by a hash

- **Status:** Accepted (implemented, #767; the help files are open, #770)
- **Date:** 2026-12-28
- **Related:** #767, #708, #714, #407, #763, #770, #813; ADR-1066 (amended: the deploy), ADR-1550, ADR-1654, ADR-1711, ADR-1728, ADR-1731

## Context

The QB64-PE IDE compiled by QBooster runs in a page and builds programs there (ADR-1711, ADR-1731). Two things kept it off the Pages site: the licence of the IDE's source was not settled (#708), and nobody had looked at what a compiler of 81 MB does to a site that is a git branch.

Measured on 2026-12-28:

- GitHub documents, for Pages: a published site of at most 1 GB, soft limits of 100 GB of traffic a month and 10 builds an hour, and 10 minutes for a deployment. For git: a warning over 50 MiB for a file, a refusal over 100 MiB.
- `gh-pages` held 1,097 MB of files, 906 MB of them previews of 49 closed pull requests. The clean-up of a closed pull request waits in the concurrency group of the deploys, and GitHub cancels a waiting job when another one arrives, unless the group has `queue: max` (#407).
- Pages sends `.wasm` as `application/wasm`, with gzip when the browser accepts it, and `cache-control: max-age=600` with everything. Whether it also compresses a file of 74 MB is not known.
- The compiler's module is 74.5 MB, 22.5 MB with `gzip -9`. The other 75 files that the builder downloads are 7.0 MB, 1.9 MB with gzip. The IDE's own module is 3.6 MB.

## Decision

### What may be published

The project decided on 2026-12-28 that the IDE, the in-page compiler (the pinned interim Clang and LLD package) and the prebuilt kit may be published on this repository's GitHub Pages site. QB64's own licence file places all parts of its distribution without a separate licence under MIT and lists none for the source of the IDE and the compiler. QB64-PE's main source file states MIT as its copyright value, and its licence file for the runtime is MIT with the Phoenix Edition team named. Our own Clang and LLD (ADR-1728) take the place of the interim package with #813. The conditions:

- The notices of QB64, QB64-PE and every third-party part of the page are published with it and linked from it.
- The help files (`internal/help`) are not published until their terms are known (#770). The converters of `internal/support/converter` are left out too: one names another author and is "used by permission", which is not MIT, and a page cannot run them.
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

### The page

- **`apps/ide/index.html`** (from `apps/ide/index.html` of the repository) says that JSPI is needed, how much is downloaded when the IDE opens and how much more at the first F5, that the help is not there, that it is not an official build of the QB64-PE project, and what becomes of a program. It links to the notices. It loads nothing of the IDE before its button is pressed.
- The button puts the version's own `index.html` in place of the page, with a `<base>` that leads to `ide/v/VERSION/`. So the address stays `apps/ide/`, and with it the key of anything the page keeps later, when the version changes.
- **What is saved stays, and nothing else.** The IDE starts in `/home/web_user`, which the page keeps, as every web build does (ADR-1067), in a database of the browser named after `apps/ide/`: what Ctrl+S saves there, or in a folder in it, is there at the next visit, also with another version of the page. What is not saved is lost with the page, and so is what is saved in another folder. Clearing the site's data removes the files, and a preview has another address and so files of its own, which do not move to the final one.
- **A link cannot give the IDE a program.** Other pages take arguments from `?args=`; this one is built with `--fixed-args` (`scripts/web-build.sh`), and its `page.js` ignores them. A program runs only when the person presses Run. The other parameters of ADR-1066 work here as in every page, `?scale=`, `?console=` and `?touch=`: they change the size of the picture, whether console text stays over it and the touch controls, and nothing of what the IDE does.
- **A file that does not come** is asked for once more and then named, with a Reload button: the start page does so for the version's `index.html`, that page for its files (ADR-1066), and the Builder and the program's frame for theirs (ADR-1731).
- **Other apps.** All apps of the site have one origin, so what the IDE runs must not have it: a program runs in ADR-1731's frame, whose origin is its own, and cannot open the site's storage.- **Help.** The IDE fetches a missing page of its wiki through `curl` (`source/ide/wiki/wiki_methods.bas`). The page answers that `curl` is there, fetches nothing, and shows that the help is not here and where it is on the web. The IDE then shows its own message that the download failed. An insertion (ADR-1711) skips the IDE's three tries of 3.3 seconds each before that. Fetching the pages from the wiki is #770.
- The gallery has the IDE as an entry with `"kind": "ide"`. Its card says that this is not an official build, and its licence link leads to the version's `credits.html` (`scripts/web-site.sh` puts the address in). The run page of ADR-1731 is not an entry.

### Notices

`credits.html` and `licenses/` are part of each version, and the IDE's page links to them. `scripts/web-ide.sh` puts them together: QB64-PE's from the install, those of the kit (QBooster and its parts, Emscripten, musl, LLVM's runtime parts), and those that the compiler in use has beside it in `licenses/`, with a `SOURCE.txt` that says what it is. So another compiler brings its own notices with it. Ours has 16 texts, which its build takes from the sources: LLVM, Clang, LLD, the parts of LLVM's support library with notices of their own (among them Unicode's for the names of its characters), and Emscripten, musl, libc++, libc++abi and compiler-rt, which are linked in. They count for the `id`, so none can be missing or another one. The compiler's headers are in the kit, with LLVM's licence.

### What the guards allow

Everything that was refused before still is, but for one place.

- `scripts/web-ide-publish.sh` copies the files that `tools/web-ide/published.txt` lists, and no others.
- `scripts/web-ide-check.sh`, called by `apps-check.sh --site`, checks the site that is deployed: `apps/ide/` has only its `index.html`; `ide/v/` has only the version that this names, with exactly the files of `published.txt`; those that are the repository's equal it; the data package has exactly the files of `tools/web-ide/stage.sha256`, by path and content, and no byte besides; `ide/files/` has exactly what `files.json` lists, only of the compiler, the kit and qbooster, each with the sum of its name, and the runtime's headers equal the repository's; the compiler's two files and its notices have the `id` of `tools/web-llvm/manifest.id`, and its manifest is the one that `scripts/web-llvm.sh` writes for them, with the pinned commit, versions and options; every notice is linked. This is a list of what may be there, so a help file, the source, the C made from it, a log or a screenshot is refused whatever its name.
- `apps-check.sh` refuses the IDE, the compiler and the kit anywhere else in the site, as before by names and strings (#763), and a copy of any file of `ide/`, under whatever name, those of `ide/files/` also unpacked.
- `apps-check.sh` refuses a file of the IDE's source anywhere in the site, by its SHA-256, also packed in `ide/files/`. A visitor's browser fetches the source from its project, on request (ADR-1929).
- `scripts/web-unpublished-test.sh` allows `ci.yml` one line that runs the publish script and one artifact, `web-app-ide`, which the `site` job takes. It and the artifact `site` are kept for one day. A job that is started again within that day finds them; later, all jobs of the run have to be started again.

### The deploy

`scripts/pages-deploy.sh` replaces the action `peaceiris/actions-gh-pages`, which can neither share files between the site and a preview nor remove anything.

- It makes one commit on top of the branch and pushes it without force. When another push came first, or something of the branch cannot be read, it starts again. History is never rewritten.
- It writes the root only for `refs/heads/main`. That a run does not put an older site back is the work of `scripts/pages-order.sh` before it (ADR-1773), which compares the numbers of the runs. The script does not compare commits as well: a run of `main` with a later number never has an older commit, so that would find nothing more.
- It stops at an `apps/ide/index.html` that does not name one version, since it could not tell then what is in use.
- It fetches commits and directories, not files: 0.5 MB in 2 s for the 596 commits of 2026-12-28.
- It computes the name of everything in `ide/` from the content and stops when one does not fit; a file is one gzip member and nothing after it, which is what browsers unpack. A preview changes nothing outside `pr-N/` but to add to `ide/`.
- **What this protects against is mistakes.** The `pages` job runs the script of the base branch for a preview, so a pull request that breaks the script does not break the site. It does not hold off an author with write access to the repository: a pull request from a branch of it brings its own workflow, whose job may write to `gh-pages`. A fork's pull request gets no such job.
- `main`'s deploy also removes the versions and files that no page names any more, and the previews of pull requests that are not open.
- **The two days are for `main`'s page only.** A version that only a preview named goes with the next deploy of `main` after the preview has left it. A tab with the old preview then has to be loaded again.
- The jobs that push the branch have `queue: max`, so that a waiting one is not cancelled.

### The builder

An entry of `files.json` can have `url` and `packed` (`scripts/web-pack.mjs` writes them). The Builder (`tools/web-run/build.mjs`) then downloads that address, unpacks it with `DecompressionStream` and checks the sum of the unpacked bytes. A server that names the compression in a header, so that the browser has unpacked the file already, does no harm. The browser is asked to use a kept copy whatever its age; one that turns out damaged, or a kept answer that the file is missing, is asked for again, once. Without that a file that was missing for a moment would stay missing in that browser.

### Where the compiler comes from

The page has our own Clang and LLD (ADR-1728). Their build is reproducible and its `id` is in the repository, so it does not matter where the files come from: `scripts/web-llvm.sh verify` accepts only those with that `id`. The job `web-ide` takes the first of these that has them (the action `web-llvm` with `mode: need`):

1. The Actions cache.
2. The published site itself. Each version has the compiler's `manifest.json` beside its notices. `scripts/fetch-web-llvm.sh` looks in `gh-pages` for a version whose manifest has the `id`, and takes the notices from it and the two large files from `ide/files/`. It works in every pull request and on a development machine.
3. A build in that job, about 25 minutes, saved in the cache. It is reached only with an `id` that nobody has published yet.

- **Without a compiler the job fails and nothing is deployed.** The site then keeps the version it has, with its compiler, and the run says so in an error and in its summary. The page never gets a compiler other than the pinned one, neither the one before nor the interim package: the kit comes from the same LLVM commit, and no test would have seen the mixture. A published version whose files are not those of its `id` is passed over with a message; the next version is tried, and then the build.
- **Previews.** An entry of the cache that a pull request made cannot be read on `main`. It need not be: the preview has put the files into the shared `ide/files/`, and `main`'s run after the merge finds them there. If a deploy of `main` between the end of the preview and that run removed them, step 3 builds them once more.
- A page that is open during a change of the compiler still gets the files of its version: they stay as long as it does.

## Growth

| | History of the branch | Published site |
|---|---|---|
| First deploy | about 26 MB | about 29 MB |
| A deploy with another IDE, runtime or translator | about 1.2 MB | 4 MB as long as that version is kept |
| A deploy with another compiler | about 22.5 MB | 22.5 MB, and the old one goes with the last version that needs it |
| Any other deploy, and a preview of a version that is there | nothing | nothing |

The first deploy of `main` also takes the previews of closed pull requests off the site.

What was once added stays in the history. A first visit with a Run downloads about 26 MB, so 100 GB is about 3,800 such visits a month.

## Alternatives

- **One directory for each version of the whole page.** Simple, but each change of the runtime adds the compiler again, or the kit when only the compiler has a directory of its own.
- **Files under the preview's own `pr-N/`.** 25 MB for each preview, in the site and, for each new compression, in the history.
- **A release or another host for the compiler.** Outside the decision.
- **`actions/deploy-pages`**, which has no branch. Needs another repository setting, and each deploy would have to put together `main` and every preview from artifacts that expire (ADR-1066).

## Evidence

- `scripts/pages-deploy-test.sh` (`make test`): on local repositories, everything under "The deploy", with a push that comes first, each read failing once, a list of pull requests that cannot be had, and each refusal.
- `scripts/web-run-test.sh packed` (CI job `web-run`): a build from shared files; a file that is damaged, cut short, longer, another one, missing, damaged only the first time, and already unpacked; and with the browser's own cache a file that was missing or damaged and then is there, and one that is kept.
- `scripts/web-ide-publish-test.sh` (CI job `web-ide`): what is published is exactly the list, and the guard refuses each kind of file that is not.
- `scripts/web-ide-test.sh` (CI job `web-ide`): `help`, without the files, and `link`, an address with arguments.
- `scripts/web-ide-site-test.sh` (CI job `site`): in the assembled site, what the page says and its sizes, F5, the notices, what a program can see; and after real runs of the deploy script on a local repository, two versions with different compilers side by side: a preview, a page that was open during the change, and the next visit, each with requests for one version only; a program that is saved and opened again after the page got another version; and each of the page's files missing, refused, cut short, silent and slow (`scripts/web-load-test.mjs`).

### Our own compiler against the interim one (#813)

Both versions as published, from GitHub Pages, one after the other in headless Chrome on an i7-6700, 2026-12-29. Two values are two runs. "Next visit" is a new Builder in the same browser, whose files the browser has kept, with no compiled part kept; the first Builder and its workers are still there. The builder has two workers unless one is named.

| | interim | our own |
|---|---|---|
| Compiler, packed / unpacked | 22.7 / 74.8 MB in 38 files | 22.3 / 66.2 MB in 2 files |
| All that the first F5 downloads, packed | 24.5 MB | 24.1 MB |
| Small program: first F5 | 13.5 s, of it 12.9 s download | 12.4 and 13.8 s, of it 11.4 and 13.1 s download |
| Small program: next visit / again, unchanged | 1.2 s / 0.1 s | 0.9 and 1.0 s / 0.1 s |
| SSS: next visit | 15.3 and 18.2 s | 11.0 and 14.6 s |
| SSS: its C compiled in that | 10.4 and 12.7 s | 5.9 and 8.9 s |
| SSS: again, unchanged | 4.1 and 4.7 s | 4.5 and 5.1 s |
| SSS with one worker: next visit | 26.0 s | 17.3 s |
| Program with functions as large as the IDE's: next visit | stopped after 120 s | 10.2 s |
| the same with one worker | stopped after 120 s | 16.4 s |
| Largest tool in memory: SSS / large program | 263 MB / not built | 294 / 424 MB |
| Chrome in all, first F5: small program | 478 MiB | 560 and 583 MiB |
| Chrome in all, first F5: SSS | 1,076 and 1,086 MiB | 1,171 and 1,059 MiB |
| Chrome in all, first F5: SSS with one worker | 895 MiB | 998 MiB |
| Chrome in all, first F5: large program | 4,648 MiB, then stopped | 1,229 MiB |
| the same with one worker | 2,874 MiB, then stopped | 867 MiB |
| Chrome in all, a second Builder in the same page: SSS | 1,197 and 1,116 MiB | 1,656 and 1,108 MiB |
| the same: large program | not built | 2,081 MiB |
| the same with one worker: SSS / large program | 1,007 MiB / not built | 862 / 1,423 MiB |

- A small program needs about 80 to 100 MiB more than with the interim compiler, and so does SSS with one worker; with two workers SSS needs about the same. Why was not looked into.
- The time of a first F5 is the download. It varied between 11 and 19 s for the same files.
- `scripts/fetch-web-llvm.sh` took 35 s from the published preview. In the pull request's first full run neither the cache nor the site had the compiler, and the job `web-ide` built it.
- The page builds the IDE's own source in 10.0 and 14.7 s on CI runners, in 32 parts, with 245 MB for the largest tool (`web-ide-self`).
