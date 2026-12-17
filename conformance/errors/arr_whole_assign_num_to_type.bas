' expect: conformance/errors/arr_whole_assign_num_to_type.bas:7: error: type mismatch: assigning LONG to TYPE T
' qb64pe: Expected = similar user defined type
TYPE T
    n AS LONG
END TYPE
DIM a(1) AS T, b(1) AS LONG
a() = b()
