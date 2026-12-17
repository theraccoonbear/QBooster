' REDIM AS type list, with _PRESERVE and with SHARED: every array of the list gets the type
$CONSOLE:ONLY
REDIM AS LONG a(3), b(1 TO 2)
REDIM SHARED AS _UNSIGNED INTEGER c(2), d(1)
REDIM AS STRING * 2 e(1), g(1)
a(3) = 7: b(2) = 8: c(2) = 65535: d(1) = 9: e(1) = "abc": g(1) = "d"
PRINT a(3); b(2); c(2); d(1); "["; e(1); "]["; g(1); "]"
REDIM _PRESERVE AS LONG a(5), b(1 TO 4)
PRINT a(3); b(2); UBOUND(a); UBOUND(b)
REDIM AS LONG a(2), b(2)
PRINT a(2); b(2); UBOUND(a)
s
SYSTEM

SUB s
    REDIM AS DOUBLE x(2), y(3)
    x(2) = 1.5: y(3) = c(2)
    PRINT x(2); y(3); d(1)
END SUB
