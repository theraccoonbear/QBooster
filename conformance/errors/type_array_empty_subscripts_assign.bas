' expect: conformance/errors/type_array_empty_subscripts_assign.bas:7: error: Expected array index
' qb64pe gives the same message: no whole-array assignment between array elements of a TYPE
TYPE T
    q(1 TO 2) AS INTEGER
END TYPE
DIM x(1) AS T, y(1) AS T
x(0).q() = y(0).q()
