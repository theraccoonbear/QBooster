' expect: conformance/errors/clipboard_udt.bas:7: error: String required for sub
$CONSOLE:ONLY
TYPE q
a AS LONG
END TYPE
DIM u AS q
_CLIPBOARD$ = u
SYSTEM
