' expect: conformance/errors/type_dot_after_element.bas:8: error: Invalid . after element
$CONSOLE:ONLY
TYPE pt
    x AS LONG
END TYPE
DIM a(3) AS pt
a(1).x = 1
PRINT a(1).x.y
SYSTEM
