' Probes name() as an argument for a non-array parameter (the first element, by reference) and name() of an array parameter inside a SUB
$CONSOLE:ONLY
DIM a(1 TO 3) AS LONG
a(1) = 3
bump a()
PRINT a(1)
PRINT twice(a())
DIM s(2) AS STRING
s(0) = "ab"
addx s()
PRINT s(0)
show a()
PRINT a(1)
DIM i(1) AS INTEGER
i(0) = 4
bump (i())
PRINT i(0)
SYSTEM
SUB bump (x AS LONG)
    x = x + 1
END SUB
FUNCTION twice (y AS LONG)
    twice = y * 2
END FUNCTION
SUB addx (t AS STRING)
    t = t + "x"
END SUB
SUB show (z() AS LONG)
    PRINT z()
    z() = 8
    PRINT z(LBOUND(z))
END SUB
