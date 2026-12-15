# ADR-0014: $EMBED paths are source-relative with `./`, otherwise relative to the working directory; embedded bytes are C arrays

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #8, #12; ADR-0007

## Context

`$EMBED:'file':'HANDLE'` makes the file's bytes available through `_EMBEDDED$("HANDLE")`. SSS writes its paths as `assets/...` without `./`, and qb64pe could not resolve that form in a scratch test.

qb64pe's `$EMBED` branch (source/qb64pe.bas, the metacommand handler) resolves the file as follows:

- a path starting with `./` or `.\` is relative to the directory of the main source file (`path.source$`, non-IDE mode);
- otherwise, a path containing a slash has its directory part checked with `_DIREXISTS` and canonicalised with `CHDIR`/`_CWD$`, which are relative to qb64pe's own working directory;
- a path with no slash goes to `_FILEEXISTS` as it is, again relative to that working directory.

Scratch probes with qb64pe 4.5.0, run from a directory holding the data files, source and handle compiled with `-x -q -m`:

| `$EMBED` path | file present in the invoking directory | result |
|---|---|---|
| `data/a.txt` | yes | `File 'a.txt' not found` |
| `b.txt` | yes | `File 'b.txt' not found` |
| `source/peLogo.png` | no, but present in the qb64pe install | compiled; `LEN(_EMBEDDED$("L"))` printed 17438, the file's size |
| `./data/a.txt` with handle `A`, used as `"a"` | yes | `Embed-Handle 'a' is undefined (check your $EMBED lines)` |

So a path without `./` is relative to the qb64pe install directory, not the invoking directory and not the source directory. SSS's build script (`tools/buildqb`) agrees: it links its `assets/` into the install directory for this reason. Handles are matched case-sensitively, at compile time, and `_EMBEDDED$` accepts only a string literal. A handle is a letter followed by letters and digits. A file or handle used twice is an error. An `$EMBED` that is never referenced is not embedded.

## Decision

- A path starting with `./` or `.\` is relative to the directory of the main source file (also when the `$EMBED` is in an included file), as in qb64pe. This is the only form with a conformance case that is blessed (`embed_basic`, `embed_forms`).
- Any other path is used as written, so it is relative to the working directory of qbooster. qb64pe's base for this form, its install directory, has no counterpart in qbooster; the working directory is the same place in SSS's setup (the install's `assets/` is a link to the SSS checkout's `assets/`, and SSS is built from its root). `scripts/sss-tests.sh` therefore runs qbooster from the SSS root. This form cannot be blessed, because the base differs by design; it is covered by the SSS tests that embed `assets/...`.
- Backslashes in a path are read as slashes.
- The validity checks and their wording follow qb64pe: missing file, empty file name or handle, handle characters, duplicate file or handle (reporting the earlier line), `_EMBEDDED$` with an undefined or differently-cased handle, with a non-literal argument, or with an empty one. Each has a `conformance/errors/embed_*.bas` case that qb64pe also rejects. qbooster's messages carry qbooster's own `file:line:` prefix and print the path as resolved relative to the working directory, where qb64pe prints an absolute one.
- The registry is `compiler/src/embed.c`, filled by the lexer when it meets the metacommand (so an `$EMBED` in a skipped `$IF` branch is ignored). `_EMBEDDED$` lives in the `embed` feature group (`bi_embed.c`). Only used embeds are emitted, each as `static const unsigned char qb_embed_N[]` in the generated C, and the call copies it into a string.

## Consequences

- Programs that rely on the install directory holding a file (not through `./`) must be run from the directory their paths are relative to. A program using absolute paths works as in qb64pe.
- The data is read at transpile time; the generated C is self-contained, with no file access at run time.
- Large assets make large generated C files (about 4 characters per byte); this is accepted until it shows up in build times.

## Evidence

`conformance/embed_basic.bas`, `embed_forms.bas`, `conformance/errors/embed_*.bas`; qb64pe 4.5.0 source/qb64pe.bas (`$EMBED` branch and the `_EMBEDDED` case of evaluatefunc); the probe table above; SSS `tools/buildqb` (comment on `$EMBED` paths).
