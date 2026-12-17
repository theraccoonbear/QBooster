' Probes blanks around the '.' of a TYPE element: a . b, a .b, a. b, x ( 0 ) . b, nested, in reads, stores, LBOUND and SUB arguments
$CONSOLE:ONLY
TYPE Inner
    d(1 TO 3) AS INTEGER
    v AS LONG
END TYPE
TYPE Outer
    a(0 TO 3) AS LONG
    n AS Inner
    s AS STRING
END TYPE
DIM t AS Outer
DIM x(2) AS Outer
t . a(1) = 5
t .a(2) = 6
t. a(3) = 7
t . s = "spaced"
x ( 1 ) . a(0) = 9
x(2) . n . d(2) = 11
x ( 2 ).n .v = 12
t . n. v = 13
PRINT t . a(1); t .a(2); t. a(3); t.a(1) + t . a(2)
PRINT x ( 1 ) . a(0); x(2) . n . d(2); x(2).n.v; t.n . v
PRINT t . s; LEN(t .s)
PRINT LBOUND(t . a); UBOUND(x ( 2 ) . n . d)
Show t . a(3), x(2) . n
SYSTEM

SUB Show (v AS LONG, i AS Inner)
    PRINT v; i . d(2); i .v
END SUB
