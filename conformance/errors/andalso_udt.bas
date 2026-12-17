' expect: conformance/errors/andalso_udt.bas:7: error: type mismatch: '_ANDALSO' is not defined for TYPE values
$CONSOLE:ONLY
TYPE T
    a AS LONG
END TYPE
DIM t AS T
PRINT t _ANDALSO 1
SYSTEM
