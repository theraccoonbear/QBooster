' expect: conformance/errors/clipboardimage_udt.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE q
a AS LONG
END TYPE
DIM u AS q
_CLIPBOARDIMAGE = u
SYSTEM
