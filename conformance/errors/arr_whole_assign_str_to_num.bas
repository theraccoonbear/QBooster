' expect: conformance/errors/arr_whole_assign_str_to_num.bas:4: error: type mismatch: assigning a string to a number
' qb64pe: Illegal string-number conversion
DIM a(1) AS LONG, s(1) AS STRING
a() = s()
