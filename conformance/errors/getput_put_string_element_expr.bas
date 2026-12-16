' expect: conformance/errors/getput_put_string_element_expr.bas:5: error: PUT needs a variable or array element
$CONSOLE:ONLY
OPEN "x" FOR BINARY AS #1
DIM a(3) AS STRING
PUT #1, , a(1) + "x"
