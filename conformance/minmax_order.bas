' Probes: the order in which _MIN, _MAX, _CLAMP, _CAST, _ROL and _SETBIT evaluate FUNCTION arguments that print (g++: right to left).
$CONSOLE:ONLY
DECLARE FUNCTION f& (n AS LONG)
PRINT _MIN(f(1), f(2))
PRINT _MAX(f(3), f(4))
PRINT _CLAMP(f(5), f(6), f(7))
PRINT _CAST(INTEGER, f(8))
PRINT _ROL(f(9), f(10))
PRINT _SETBIT(f(11), f(12))
SYSTEM

FUNCTION f& (n AS LONG)
    PRINT "f"; n;
    f = n
END FUNCTION
