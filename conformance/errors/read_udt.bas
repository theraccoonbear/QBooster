' expect: conformance/errors/read_udt.bas:7: error: READ cannot read a whole TYPE value
$CONSOLE:ONLY
TYPE P
    x AS INTEGER
END TYPE
DIM p AS P
READ p
DATA 1
SYSTEM
