' expect: conformance/errors/open_legacy_reclen_string.bas:3: error: type mismatch: OPEN ... LEN = needs a number, got a string
$CONSOLE:ONLY
OPEN "R", #1, "f.txt", "x"
