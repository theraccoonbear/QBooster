' expect: conformance/errors/len_type_varstr_outer.bas:13: error: UDT must have fixed size
$CONSOLE:ONLY
TYPE Item
    label AS STRING
    n AS LONG
END TYPE
TYPE Box
    it AS Item
    k AS INTEGER
END TYPE
DIM c AS Box
PRINT LEN(c.k)
PRINT LEN(c)
SYSTEM
