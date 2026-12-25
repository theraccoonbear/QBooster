# ADR-1317: _GL and native library bindings are excluded and rejected at compile time

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** issues #317, #316 (M6); ADR-1048 (DECLARE LIBRARY through runtime shims), ADR-0016

## Context

The project brings QB64-PE programs to more platforms (desktop, browser, libretro, mobile); it never extends the language or adds program-visible APIs. Two groups of qb64pe 4.5.0 features cannot follow a program to those platforms:

- **OpenGL.** A program that defines `SUB _GL` gets it called on qb64pe's OpenGL render thread (`source/qb64pe.bas`: a SUB named `_GL` with no parameters sets `UseGL` and the `DEPENDENCY_GL` dependency). Inside it, the `_GL*` statements and functions (`_glClear`, `_glVertex3f`, ...) and the `_GL_*` constants call desktop OpenGL directly; qb64pe generates them from the OpenGL headers (`source/subs_functions/extensions/opengl/`). `_GLRENDER {_BEHIND|_ONTOP|_ONLY}` orders that drawing against the software screen. qb64pe's IDE keyword table (`source/subs_functions/syntax_highlighter_list.bas`) lists 338 `_GL` names. qbooster's backends are a software framebuffer presented by SDL2, a browser canvas or a libretro frontend (ADR-1054, ADR-1069); WebGL and GLES are not desktop OpenGL, and libretro cores that draw with OpenGL need a hardware-rendering context the headless backend does not have.
- **Native library bindings.** `DECLARE LIBRARY "name"` includes a C or C++ header and links a native library; `DECLARE DYNAMIC LIBRARY` loads a shared object at run time; `DECLARE CUSTOMTYPE LIBRARY` declares C functions with free-form argument types; `DECLARE STATIC LIBRARY` links a static library; a `DECLARE LIBRARY` without a name calls functions already linked into qb64pe's runtime (the C library, for example). Each ties the program to one operating system's libraries and ABI, and none of them exists in the browser or in a libretro core. ADR-1048 already accepts `DECLARE LIBRARY` only for libraries the runtime provides as shims (`curl_qb64` for SSS, `declare_library_shim` for its conformance case).

What qbooster did before this decision (each probe translated with `build/qbooster` at `e282bcb`):

| Program | qbooster |
|---|---|
| `SUB _GL` ... `END SUB`, never called | accepted silently |
| `_glClear 0` | `SUB '_GLCLEAR' is not defined` |
| `_GLRENDER _BEHIND` | `SUB '_GLRENDER' is not defined` |
| `PRINT _glGetError`, `x& = _glIsEnabled(1)`, `PRINT _GL_COLOR_BUFFER_BIT` | `'_GLGETERROR' is not a valid variable name` (and the same for the others) |
| `DECLARE DYNAMIC LIBRARY "m"`, `DECLARE CUSTOMTYPE LIBRARY`, `DECLARE STATIC LIBRARY` | `DECLARE DYNAMIC LIBRARY is not supported` (and the same for the others) |
| `DECLARE LIBRARY "m"` | `DECLARE LIBRARY "m": the runtime has no library of that name` |
| `DECLARE LIBRARY` without a name | `DECLARE LIBRARY "": the runtime has no library of that name` |

So every form but `SUB _GL` was already rejected, but the messages did not say that the rejection is a decision rather than a gap.

## Decision

- `_GL` is excluded: `SUB _GL`, `_GLRENDER` and every `_GL*` statement, function and constant. qbooster rejects them at compile time; it never accepts one silently and never makes one an implicit variable or array:
  - a `SUB _GL` definition: `SUB _GL is not supported: OpenGL (_GL) is excluded (ADR-1317)`;
  - a statement, function, constant or variable whose name starts with `_GL` and that the program does not define: `NAME is not supported: OpenGL (_GL) is excluded (ADR-1317)`, NAME in upper case with its type suffix (`_GLCLEAR`, `_GLGETERROR`, `_GLRENDER`).
  A SUB, FUNCTION or variable the program defines under a `_GL` name of its own is not affected.
- Native library bindings are excluded, except the runtime's shim libraries of ADR-1048, which stay:
  - `DECLARE DYNAMIC LIBRARY`, `DECLARE CUSTOMTYPE LIBRARY`, `DECLARE STATIC LIBRARY`: `DECLARE DYNAMIC LIBRARY is not supported: native library bindings are excluded (ADR-1317)` (with the keyword given);
  - `DECLARE LIBRARY` without a library name: `DECLARE LIBRARY without a library name is not supported: native library bindings are excluded (ADR-1317)`;
  - `DECLARE LIBRARY "name"` for a library the runtime does not provide: `DECLARE LIBRARY "name": the runtime has no library of that name; native library bindings are excluded (ADR-1317)`.
- Each message is pinned by a `conformance/errors/` case: `gl_sub`, `gl_statement`, `gl_function`, `gl_function_args`, `gl_render`, `declare_library_dynamic`, `declare_library_customtype`, `declare_library_static`, `declare_library_noname`, `declare_library_unknown`.
- `DECLARE LIBRARY` may be revisited: a later ADR may admit a library that every target can provide (as a runtime shim behind `runtime/platform.h`, the way ADR-1048 and ADR-1059 handle `curl_qb64`). `_GL` is not expected to be revisited.
- `scripts/coverage.sh` classifies these names as excluded in `docs/coverage.md`, and checks by probe that qbooster rejects every `_GL` name of qb64pe's keyword table.

## Consequences

- A program that uses OpenGL or a native library does not compile with qbooster; the message names the decision, so a person knows the program must change (or must run under qb64pe) rather than wait for an implementation.
- The excluded forms have no qb64pe oracle: qb64pe accepts them, so the `conformance/errors/` cases are qbooster's own decision, like ADR-1048's shim errors.
- `$USELIBRARY` is not affected: it includes BASIC sources from qb64pe's `libraries/` directory, not native code, and is an ordinary gap in `docs/coverage.md`.
- `SHELL`, raw TCP (`_OPENHOST`, `_OPENCLIENT`, `_OPENCONNECTION`), `_SCREENIMAGE`, `_CLIPBOARD$`, native dialogs and similar features stay in scope: they are platform-limited (each target does what it can), not excluded.

## Evidence

- `conformance/errors/gl_*.bas` and `conformance/errors/declare_library_*.bas`.
- `source/qb64pe.bas` (`SUB _GL` registration, `DECLARE LIBRARY` branch), `source/subs_functions/extensions/opengl/`, `source/subs_functions/syntax_highlighter_list.bas` in the qb64pe 4.5.0 install.
- `scripts/coverage.sh`, `scripts/coverage-probes.tsv` and the generated `docs/coverage.md` (the excluded rows and the count of rejected `_GL` names).

## Addendum: unnamed DECLARE LIBRARY (ADR-1592)

ADR-1592 amends the rule for `DECLARE LIBRARY` without a library name: such a block is accepted when every declaration in it is `getpid`, `set_foreground_window` or `logical_drives` with the signature qb64pe's own source writes. Every other unnamed block keeps the rejection and message above.
