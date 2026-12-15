' expect: conformance/errors/type_print.bas:7: error: type mismatch: PRINT of a TYPE value
$CONSOLE:ONLY
TYPE Pt
    x AS INTEGER
END TYPE
DIM p AS Pt
PRINT p
