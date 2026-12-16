' expect: conformance/errors/print_using_type.bas:7: error: type mismatch: PRINT of a TYPE value
$CONSOLE:ONLY
TYPE t
    x AS INTEGER
END TYPE
DIM v AS t
PRINT USING "##"; v
