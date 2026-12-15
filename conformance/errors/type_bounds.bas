' expect: conformance/errors/type_bounds.bas:5: error: the bounds of element 'V' must be constant integers
$CONSOLE:ONLY
DIM n AS INTEGER
TYPE Pt
    v(1 TO n) AS INTEGER
END TYPE
