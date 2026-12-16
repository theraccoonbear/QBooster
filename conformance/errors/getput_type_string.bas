' expect: conformance/errors/getput_type_string.bas:8: error: PUT of a TYPE with a variable-length STRING element is not possible (it has no fixed size)
$CONSOLE:ONLY
TYPE T
    s AS STRING
END TYPE
DIM v AS T
OPEN "x" FOR BINARY AS #1
PUT #1, , v
