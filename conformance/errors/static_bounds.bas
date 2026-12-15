' expect: conformance/errors/static_bounds.bas:6: error: a STATIC array with bounds that are not constant is not supported yet ('A')
$CONSOLE:ONLY
Grow 3

SUB Grow (n AS INTEGER)
    STATIC a(1 TO n) AS INTEGER
END SUB
