' expect: conformance/errors/arr_whole_assign_num_to_str.bas:4: error: type mismatch: assigning a number to a string
' qb64pe: Illegal string-number conversion
DIM a(1) AS LONG, s(1) AS STRING
s() = a()
