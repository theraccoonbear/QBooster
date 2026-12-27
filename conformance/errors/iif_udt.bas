' expect: conformance/errors/iif_udt.bas:7: error: User defined types in expressions are invalid
$CONSOLE:ONLY
TYPE T
    a AS LONG
END TYPE
DIM x AS T
PRINT _IIF(1, x, x)
SYSTEM
