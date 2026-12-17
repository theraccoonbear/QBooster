' expect: conformance/errors/arr_whole_assign_type_to_num.bas:7: error: type mismatch: assigning TYPE T to LONG
' qb64pe: User defined types in expressions are invalid
TYPE T
    n AS LONG
END TYPE
DIM a(1) AS T, b(1) AS LONG
b() = a()
