# ADR-1328: FIELD, LSET, RSET, LOCK, UNLOCK, FILES, RESET, _FULLPATH$ and _DIR$ follow qb64pe's Linux build

## Status

Accepted (#328). BLOAD and BSAVE are deferred to #341 (they read and write the emulated DOS memory, which needs DEF SEG, PEEK and POKE); FILEATTR stays rejected as in qb64pe ("Command not implemented").

## Decision

- `OPEN ... SHARED` and `LOCK READ | WRITE | READ WRITE` are parsed after ACCESS and dropped: libqb's `gfs_open` ignores restrictions on every target but Windows (`open_lock_clauses`).
- `LOCK` and `UNLOCK` (`[#]n [, record | [start] TO end]`) run libqb's argument checks and lock nothing, as `gfs_lock` does off Windows: error 52 for a closed file, 5 for a record below 1; a sequential file ignores the range; RANDOM records count in record lengths (`lock_unlock`).
- `FIELD` ports `file-fields.cpp`: a `qbrt_str` carries a link to a window of its file's record buffer (file number, an id unique per OPEN, offset, size). LSET and RSET write through, GET and PUT without a variable move the record, and the link is dropped when the file is closed or reopened. Assigning to a field string does not unlink it (qb64pe's observed behaviour). FIELD of a fixed-length STRING is a compile error, as in qb64pe. `LSET` and `RSET` also work on ordinary and fixed-length strings (`field_random`, `lset_rset`).
- `FILES`, `RESET`, `_FULLPATH$` and `_DIR$`: RESET closes every file; `_FULLPATH$` is error 76 for a path with nothing there; `_DIR$` follows qb64pe's Linux folder names under `$HOME`. `FILES` prints the folder, 12-column names (the 8.3 layout, whose `.` handling moves ".hidden" to ".hid"), `<DIR> ` or six spaces after each and the free space, with "." and ".." first and the rest in the host's directory order. The listing carries the host's path, order and free space, so only its error paths are conformance cases (`files_errors`); a listing was compared by hand against qb64pe on the same folder (identical but for the path and the free space). The platform calls `qbrt_plat_realpath` and `qbrt_plat_free_space` are new.
