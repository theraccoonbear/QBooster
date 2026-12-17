' expect: conformance/errors/arr_whole_assign_type_mismatch.bas:10: error: type mismatch: assigning TYPE T to TYPE U
' qb64pe: Expected = similar user defined type
TYPE T
    n AS LONG
END TYPE
TYPE U
    n AS LONG
END TYPE
DIM a(1) AS T, b(1) AS U
b() = a()
