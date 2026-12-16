' expect: conformance/errors/getput_array.bas:5: error: PUT of a whole array is not supported
$CONSOLE:ONLY
DIM a(3) AS INTEGER
OPEN "x" FOR BINARY AS #1
PUT #1, 1, a()
