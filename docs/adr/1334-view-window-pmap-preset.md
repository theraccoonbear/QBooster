# ADR-1334: VIEW, WINDOW, PMAP and PRESET are ports of libqb's viewport and window state

- **Status:** Accepted
- **Date:** 2026-12-25
- **Related:** issue #334; #549, #316; ADR-1580, ADR-1597

## Context

qtrek.bas (#549) and the graphics statements of #334 need `VIEW`, `WINDOW`, `PMAP` and `PRESET`. QB64-PE 4.5.0 keeps, in each image's `img_struct`, a viewport (`view_x1` to `view_y2`, `view_offset_x/y`), a scaling (`clipping_or_scaling` 0, 1 or 2, `scaling_x/y`, `scaling_offset_x/y`) and the window rectangle (`window_x1` to `window_y2`). The drawing routines of `internal/c/libqb.cpp` resolve their coordinates through these. Every behaviour below is pinned by a case blessed from the container's qb64pe.

## Decision

- `qbrt_img` carries libqb's fields; a graphics image starts with the viewport over the whole image and the window equal to its pixels, a text image with all zero as in libqb. `qbrt_view`, `qbrt_window` and `qbrt_pmap` (`runtime/gfx/qbrt_view.c`) are line-by-line ports of `qbg_sub_view`, `qbg_sub_window` and `func_pmap`, including the quirks the cases pin: `VIEW` does not recompute the window scaling, `PMAP` ignores the clipping flag, a `VIEW` fill covers the window rectangle, the border is one pixel outside the viewport.
- `PSET`, `PRESET`, `LINE` (plain, `B`, `BF`, `STEP`), `CIRCLE` (x, y and the radius scale by x), `PAINT` (flooding bounded by the viewport), `DRAW` (the cursor is converted to pixels at the start and back at the end and before `P`), `GET`, `PUT`, `POINT(x, y)` and `POINT(0 to 3)` resolve through `qbrt_gfx_map`; with no `VIEW` or `WINDOW` active the mapping is one test of `clipping_or_scaling`. `_PRINTSTRING` is clipped to the viewport but not offset, as in libqb. `CLS` clears the viewport and `CLS 0` the image.
- The state is part of the image: it travels with an active-page change (libqb's `apm` block), is reset by a `SCREEN` that makes new pages, and is copied by `_COPYIMAGE`.
- `PRESET` is `PSET` with the background colour by default; every form is in `gfx_preset`.
- Compile-time diagnostics are qb64pe's (`conformance/errors/view_*`, `window_*`, `preset_*`, `pmap_*`).

## Consequences

- `VIEW` with a fill or border colour on a text page or image, and a tile `PAINT` on a text image after `VIEW`, stop with "not implemented" (`conformance/failfast/view_fill_text`): qb64pe's result there is the byte-wise fill of the cell store and is not reproduced.
- `_PUTIMAGE` does not resolve its coordinates through the viewport and window of its destination or source (libqb does); `qbrt_putimage.c` keeps its note.
- qb64pe's `CLS 2` on a graphics image shorter than the font height overruns the heap; cases use images of at least 16 rows.
