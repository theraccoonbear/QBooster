' expect: conformance/errors/type_element.bas:7: error: TYPE PT has no element 'Z'
$CONSOLE:ONLY
TYPE Pt
    x AS INTEGER
END TYPE
DIM p AS Pt
p.z = 1
