# ADR-0017: TYPEs are C structs with generated init, free and copy; STATIC locals use C static storage

- **Status:** Accepted
- **Date:** 2026-12-15
- **Related:** issue #9, issue #16, PR #99, ADR-0008, ADR-0011, ADR-0013, ADR-0014

## Context

SSS defines a dozen TYPEs (`src/3d/types.bi`, `src/sys/dims.bas`, `src/audio/music.bas`): numeric elements, nested TYPEs (`E3D_Camera.pos`), array elements with constant bounds (`coords(1 To 8) As E3D_Coord`, `m(0 To 3, 0 To 3)`, `faces(1 To 8192)`), module arrays of TYPEs (`DIM SHARED enemies(1 TO MAX_ENEMIES) AS GameObj`), TYPE parameters (`cam As E3D_Camera`), whole-value assignment and `UBOUND(mesh.verts)`. It declares four STATIC scalars (`src/3d/input.bas`). The pending cases of PR #21 pin the issue's forms; more were blessed for the rest.

What qb64pe 4.5.0 generates (`qb64pe -z`, `internal/temp/main*.txt`, `global.txt`) and does:

- A TYPE value is packed bytes; a STRING element is a `qbs *` in it (8 bytes). An element is `*(T *)(base + offset)`; an array element adds `array_check(subscript - lbound, count) * size` per dimension with constant bounds.
- Stores into a TYPE element and whole-value assignments (`memcpy` of the bytes, then `qbs_set` per string) are not guarded by `is_error_pending()`, unlike plain array element stores (ADR-0011). After a failed check the store goes to element 0 (`conformance/type_oob`).
- LBOUND/UBOUND of an array element is a generated function `udt_array_bound_N(dim)` that returns the constant or raises error 9; the TYPE value is not evaluated.
- A TYPE argument in parentheses is a compile error ("File HEAL(E) not found"). STRING elements pass by reference even in parentheses; numeric elements in parentheses or of another type pass as copies (`type_args`).
- STATIC locals and the locals of `SUB ... STATIC` keep their values across calls; a STATIC array with constant bounds is allocated once (`static_locals`, `static_sub`, `static_array`, `static_forms`). `STATIC name()` in a SUB or FUNCTION declares an array too, unlike `DIM name()` (ADR-1077): every subscript is error 9 until a REDIM or DIM there allocates it, and it then keeps its elements across calls; a DIM that finds it allocated is error 10 (`static_array_redim`; #800). If a SHARED array of that name and type exists, `STATIC name()` is that array and not one of its own, so with constant bounds a REDIM or DIM of it in the SUB is error 10; `STRING * n` of another length is a compile error, as in qb64pe. An array of another TYPE is that array too, with the elements of the TYPE it was declared with (`static_array_shared_udt`). An array of another type, or one that is not SHARED, stays separate (`static_array_shared`, `errors/static_array_shared_fixlen`). A second STATIC of the name in the procedure is a compile error (`errors/static_array_shared_twice`, `_bounds`, `_type`).

## Decision

- `TYPE name ... END TYPE` is a module-level statement (`ST_TYPE`); sema resolves it in statement order, so CONSTs before it can size its arrays. Element types are the QB types except `STRING * n` (including _BYTE, the _UNSIGNED types and _OFFSET, ADR-0014) and TYPEs defined earlier; array bounds must be constant integer expressions (literals and CONSTs with `+ - * \` and negation). A TYPE is `QT_UDT` with the `Udt` in the Var or Expr.
- The lexer gives `.` between a name (or `)`) and a letter as `TK_DOT`; the parser builds `EX_FIELD` chains (`ms(i).verts(j).x`). Dotted plain names (`my.var` that is not a TYPE access) are not supported; SSS has none.
- Each TYPE is a C struct `U_NAME` with members `F_NAME` (STRING as `qbrt_str *`, arrays flattened in subscript order), plus `U_NAME_init` (zero, then new strings), `U_NAME_free`, `U_NAME_copy` when it holds strings (members copied, strings with `qbrt_str_set`), and `qbrt_udt_ops U_NAME_ops` holding all three, which also keeps an unused one from drawing a C warning. The C layout is not qb64pe's packed layout; nothing observable depends on it until `_MEM` (#15) or `LEN` of a TYPE.
- Arrays of a TYPE are `qbrt_array`s set up with `qbrt_arr_init_udt`; the runtime calls `ops->init`/`ops->free` per element on allocation, REDIM and free, and an unallocated array points at a per-TYPE zero value (`ops->dummy`). ERASE of an array that is allocated once, and ERASE or REDIM of an array element of a TYPE, use `ops->clear`: numbers become 0 and each string is emptied in place, as qb64pe's `clear_udt_with_varstrings` does, so a parameter that is one of them stays an element (`arr_elem_ref_erase`).
- Element and whole-value stores are written without the pending-error guard; a STRING element store uses `qbrt_str_set`, which stores with an error pending (like qb64pe's `qbs_set`; a store to an array element tests the pending error itself, #121).
- A TYPE parameter is a `U_NAME *`. Arguments of a TYPE must be a variable, array element or element of the same TYPE, not in parentheses. UBOUND/LBOUND of an element use `qbrt_udt_bound(dim, ndims, bounds)`.
- `STATIC` (in a SUB or FUNCTION only) and every DIM, implicit variable and REDIMmed array of a `SUB ... STATIC` declare locals with `Var.persist`: C `static` storage, set up on the first call by a `_ready` flag, never freed. STATIC arrays need constant bounds. A STATIC `STRING * n` is a static char array (ADR-0013) set to NULs on the first call.

## Consequences

- SSS's TYPE declarations, parameters and element forms translate; the SSS tests now stop at other packages: graphics statements such as `LINE` in `src/3d/poly.bas` (M3), `$EMBED` (#8) and `_DEVICES` (#10).
- A TYPE local lives on the C stack; E3D_Mesh is about 300 KB.
- Not done here: `STRING * n` elements and READ into an array or TYPE element (done since in ADR-1084, #84), `LEN` of a TYPE value, SWAP of TYPE values, FOR counters that are elements, and STATIC arrays with bounds that are not constant.

## Evidence

`conformance/type_nested`, `type_array_field`, `type_array_of`, `type_byref`, `static_locals`, `static_sub`, `static_array` (graduated from `conformance/pending/`), `type_fields`, `type_unsigned`, `type_oob`, `type_shared`, `type_args`, `static_forms`, `static_fixstr`; `conformance/errors/type_*.bas`, `static_*.bas`; qb64pe 4.5.0 `-z` output for probe programs (array-element stores, `udt_array_bound_N` in `global.txt`, whole-value `memcpy` plus `qbs_set`); `qbs_set` in `internal/c/libqb/src/qbs.cpp`.
