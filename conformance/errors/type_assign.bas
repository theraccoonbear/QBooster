' expect: conformance/errors/type_assign.bas:10: error: type mismatch: assigning TYPE B to TYPE A
$CONSOLE:ONLY
TYPE A
    x AS INTEGER
END TYPE
TYPE B
    x AS INTEGER
END TYPE
DIM p AS A, q AS B
p = q
