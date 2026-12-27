' expect: conformance/errors/open_legacy_mode_number.bas:3: error: type mismatch: OPEN needs a string, got a number
$CONSOLE:ONLY
OPEN 1, #1, "f.txt"
