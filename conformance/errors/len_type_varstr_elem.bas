' expect: conformance/errors/len_type_varstr_elem.bas:8: error: UDT must have fixed size
$CONSOLE:ONLY
TYPE Item
    label AS STRING
    n AS LONG
END TYPE
DIM a(3) AS Item
PRINT LEN(a(1))
SYSTEM
