' expect: conformance/errors/len_type_varstr.bas:8: error: UDT must have fixed size
$CONSOLE:ONLY
TYPE Item
    label AS STRING
    n AS LONG
END TYPE
DIM a AS Item
PRINT LEN(a)
SYSTEM
