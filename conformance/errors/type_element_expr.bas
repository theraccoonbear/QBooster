' expect: conformance/errors/type_element_expr.bas:7: error: Element not defined
$CONSOLE:ONLY
TYPE pt
    x AS LONG
END TYPE
DIM p AS pt
PRINT p.zz
SYSTEM
