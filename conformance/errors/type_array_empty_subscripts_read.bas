' expect: conformance/errors/type_array_empty_subscripts_read.bas:7: error: Expected array index
' qb64pe gives the same message: an array element of a TYPE takes no empty subscript list
TYPE T
    q(1 TO 2) AS INTEGER
END TYPE
DIM x(1) AS T
PRINT x(0).q()
