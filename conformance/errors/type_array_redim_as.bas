' expect: conformance/errors/type_array_redim_as.bas:7: error: DIM: Expected ,
$CONSOLE:ONLY
TYPE T
    a(0 TO 3) AS LONG
END TYPE
DIM t AS T
REDIM t.a(0 TO 3) AS LONG
SYSTEM
