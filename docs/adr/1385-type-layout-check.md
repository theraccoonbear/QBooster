# ADR-1385: _MEM and _OFFSET of TYPE values only for TYPEs whose C layout is qb64pe's packed one, checked at compile time and asserted in the C

- **Status:** Accepted
- **Date:** 2026-12-17
- **Related:** issue #385; ADR-0017 (TYPEs as C structs), ADR-1015 (`_MEM`), ADR-1374 (the compile-tests ratchet)

## Context

qb64pe packs a TYPE: each element starts right after the one before, with no padding. qbooster emits a TYPE as a C struct (ADR-0017), which the C compiler pads to the alignment of its members. Through `_MEM`, `_MEMGET`, `_MEMPUT`, `_MEMCOPY` and `_OFFSET` a program sees the bytes of a TYPE value, so a padded C struct gives other sizes, offsets and contents than qb64pe (`conformance/pending/mem_udt`: a LONG, a DOUBLE and a `STRING * 3` are 15 bytes in qb64pe, 24 in C). Until now all of these were compile errors.

Two ways were weighed:

- **A: pack the C structs** to qb64pe's layout (`#pragma pack` or byte arrays with accessors). Every TYPE matches, but packing is not C99, and every element access of a misaligned element becomes an unaligned load: a trap or a slow path on some aarch64 and wasm configurations, and a cost on every TYPE access of every program, not only those that use `_MEM`.
- **B: check the layout at compile time.** A TYPE whose elements all start at a multiple of their own alignment in the packed layout, and whose packed size is a multiple of its largest alignment, has no padding under any C ABI, because no ABI aligns a number beyond its size. For such a TYPE the C struct already is qb64pe's layout.

Measured consequences: in the qb64pe compile tests, `arrays/46_Mem_Parent` (`_MEM` of an array of a TYPE of 50 LONGs) needs only B; `arrays/test_mem_vs_len` also needs `LEN` of arrays (a later PR of #385). In Super-Spaceguy-Shooter, 4 of 12 TYPEs are padded in C (`E3D_Polygon` 98 packed against 100, `E3D_Face` 34/36, `GameObj` 62/64, `E3D_Mesh` 376836/393224), and it uses no `_MEM` or `_OFFSET` of a TYPE value, so B costs it nothing and A would add unaligned accesses to its hot paths.

## Decision

B. `compiler/src/bi_mem.c` (`layout_align`) checks the TYPE of the variable or array that a `_MEM` or `_OFFSET` of a TYPE value, an array of a TYPE, or an element of one refers to, recursively through nested TYPEs:

- numbers align to their size, `STRING * n` to 1, a TYPE to the largest alignment inside it; member arrays count their values back to back;
- an element at a packed offset that is not a multiple of its alignment, or a TYPE whose packed size is not a multiple of its alignment, is a compile error naming the TYPE, the element, its packed offset and the alignment (`errors/mem_type_value`, `errors/mem_type_nested`, `errors/mem_type_end`, `errors/mem_type_element_padded`, `errors/offset_type_padded`);
- a `_FLOAT` element (32 bytes in qb64pe, `long double` here) and a variable-length STRING element are compile errors naming the element (`errors/mem_type_float`, `errors/mem_type_varstr`).

Each TYPE that passes is marked (`Udt.layout`), and the emitter writes a C99 compile-time assertion after its struct, `typedef char U_T_layout[sizeof(U_T) == N ? 1 : -1];` with N the packed size, so a target whose C layout differs fails to compile instead of running with other bytes.

What qb64pe gives, from the blessed cases:

- `_MEM(t)`: SIZE and ELEMENTSIZE the packed size, TYPE 32768; `_MEM(a())` and `_MEM(a(i))`: the array from that element, TYPE 98304, ELEMENTSIZE the packed size (`mem_type_layout`).
- `_MEM` of an element of a TYPE value (`t.p`, `t.p.y`, `a(i).q(2)`): the block of the variable or array element holding it, from the element on to its end (for an array, the end of the array), TYPE 32768 (98304 in an array), ELEMENTSIZE the TYPE's size for an element that is a TYPE and 1 for any other, locked by the scope even in an array (`mem_type_element`). qb64pe generates `func__mem(base + offset, bytes - offset, ...)` with the element's byte offset written twice, so every subscript in it, of the array and of the element's own array elements, is evaluated twice (`mem_type_element_subscripts`); qbooster emits the offset (from `offsetof` and the subscripts) twice into `qbrt_mem_from` in the same way. `_OFFSET` evaluates each once.
- `_OFFSET` of a TYPE value or of an element of one is its address (`offset_type`).

## Consequences

- A padded TYPE stays a compile error for these functions; rearranging its elements (largest first) or adding a filler element makes it pass. Programs that do not use `_MEM` or `_OFFSET` on TYPEs are unaffected, and no TYPE access anywhere becomes unaligned.
- `_MEM` of a whole array element that is a TYPE or `STRING * n` (`t.q` without subscripts) remains unsupported, as before.
- `conformance/pending/mem_udt` (a LONG then a DOUBLE: padded) stays pending as the record of a padded TYPE.

## Evidence

- Cases: `mem_type_layout`, `mem_type_element`, `mem_type_element_subscripts`, `offset_type`, and the `conformance/errors/` cases above.
- `arrays/46_Mem_Parent` in `conformance/qb64pe-tests-passing.txt`.
- SSS sizes: its TYPE declarations compiled by qbooster with `sizeof` printed for each struct, against qbooster's packed size.
