# ADR-1232: RANDOM files, GET/PUT, SEEK and LOC follow libqb's gfs layer; TYPEs are packed for GET/PUT

- **Status:** Accepted
- **Date:** 2026-12-16
- **Related:** #232, #227, #246, ADR-0004, ADR-0009, ADR-0017

## Context

`OPEN ... FOR RANDOM`, `GET #`, numeric and TYPE `PUT #`, `SEEK` (statement and function) and `LOC` were rejected (ADR-0009), so `conformance/pending/input_dollar_seek` could not graduate. libqb (qb64pe 4.5.0, `internal/c/libqb.cpp`, `libqb/src/gfs.cpp`) defines them over one file position per file:

- `sub_open`: no `FOR` is RANDOM; `LEN =` of 0 or below -1 is error 5 before any other check, in every mode; a RANDOM file's record length is 128 unless `LEN` gives another (-1 keeps 128); other modes ignore it.
- `sub_get`, `sub_put`: 52, then 54 for a file that is not RANDOM or BINARY, then 75, then 59 for an element longer than the RANDOM record, then 63 for a record number or position below 1. The position is `(recno - 1) * reclen` (RANDOM) or `pos - 1` (BINARY). `gfs_read` zero-fills what it could not read and sets EOF; in RANDOM a shorter element moves the position to the next record, unless the read came up short (`sub_put` moves it even past the end).
- `sub_put2`, `sub_get2`: a variable-length STRING in RANDOM has a 2-byte length before it, or 8 bytes above 32767 (bit 15 of the first two set). `sub_get2` reads the whole record: no bytes give `""` without a move; a length beyond the record is 59 with the position back at the record's start; a record length below 2 is 59. In BINARY a STRING reads as many bytes as it holds.
- `sub_seek`: a record number in RANDOM, a 1-based byte position otherwise; below 1 is 63; any mode may seek. `func_seek` is the next record or position, `func_loc` the record (RANDOM), the byte position (BINARY) or the position divided by 128 (INPUT, OUTPUT, APPEND). `gfs_setpos` clears EOF when the position is within the file.
- OUTPUT files are written at the position, so `PRINT #` after `SEEK` overwrites and a gap is zeros; APPEND files (`std::ios::app`) write at the end while the position still advances from where SEEK put it.
- GET and PUT move a variable's memory image (`byte_element`). qb64pe's TYPEs have no padding, a `STRING * n` element is its n bytes, and a TYPE with a variable-length STRING is a compile error ("UDT must have fixed size"). `_FLOAT` is 32 bytes wide. PUT of an expression that is not a variable is a compile error (`Expected variable name/array element`).

## Decision

- `runtime/core/qbrt_file.c` ports these functions over its file table (a record length and an append flag added) and `platform.h`'s positioned reads and writes: `qbrt_get_bytes`, `qbrt_put_bytes`, `qbrt_get_str`, `qbrt_put_str`, `qbrt_seek`, `qbrt_seek_pos`, `qbrt_loc`; `qbrt_open` takes the record length.
- `compiler/src/bi_file.c` parses `OPEN` with or without `FOR` and with `LEN =`, `GET`/`PUT [#]n, [pos], var` and `SEEK [#]n, pos`, and adds the `SEEK` and `LOC` functions. A variable-length STRING goes through `qbrt_get_str`/`qbrt_put_str` (PUT took any string expression until #248, which rejects it as qb64pe does); a number or `STRING * n` passes its storage; a TYPE value is packed. The C struct of a TYPE is padded, so the emitter writes `U_<name>_pack`/`_unpack` and `U_<name>_bytes` (the packed size) for a TYPE used with GET or PUT, nested TYPEs included, only in the direction used.
- Rejected with a diagnostic: GET/PUT of `_FLOAT` or of a TYPE holding one (the bytes past the x87 value are not pinned), of a TYPE with a variable-length STRING, of a whole array, of `_MEM`, PUT of anything but a variable or array element (qb64pe: "Expected variable name/array element"; a numeric or string expression, literal, CONST or FUNCTION call; since #248 for strings), and GET/PUT without a variable (FIELD records).

## Consequences

- `input_dollar_seek` graduates (ADR-0004; it had no driver).
- `_OFFSET` is 8 bytes in a record on every host (ADR-0014); qb64pe's 32-bit builds would write 4.
- `LINE INPUT #` on a BINARY file whose line ends within two bytes of the end differed from libqb's `file_line_input_string_binary`; that predated this change and was #246, pinned by `conformance/pending/line_input_binary_end`. #246 ports the function and graduates the case (with `line_input_binary_ends`).
- libqb's `sub_get2` copies a string from its record buffer even past the record's end when a header of 8 bytes, or a length near the record's, says so; qbooster gives zeros there. No case pins those bytes.

## Evidence

`conformance/random_numbers.bas`, `random_len.bas`, `random_strings.bas`, `random_types.bas`, `binary_getput.bas`, `seek_modes.bas`, `random_errors.bas`, `input_dollar_seek.bas`; `conformance/errors/open_mode.bas`, `getput_array.bas`, `getput_field.bas`, `getput_float.bas`, `getput_float_type.bas`, `getput_not_variable.bas`, `getput_type_string.bas`; `conformance/line_input_binary_end.bas` (pending until #246).
