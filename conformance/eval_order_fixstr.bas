' STRING * n targets and operands next to FUNCTION calls: assignment, reads and SUB arguments (issues #129, #84)
$CONSOLE:ONLY
TYPE FT
    x AS INTEGER
    f AS STRING * 4
END TYPE
DIM SHARED tr AS STRING
DIM i AS INTEGER, fa(20) AS STRING * 4, q(20) AS FT, s AS STRING

tr = "": fa(T(1)) = TS(2): PRINT "1 "; tr; " ["; fa(1); "]"
tr = "": q(T(1)).f = TS(2): PRINT "2 "; tr; " ["; q(1).f; "]"
i = 1: fa(i) = "abcdef" + STR$(GI(i)): PRINT "3 ["; fa(1); "] ["; fa(11); "]"
i = 1: fa(GI(i)) = "xy": PRINT "4 ["; fa(11); "]"
i = 1: q(i).f = STR$(GI(i)) + "zz": PRINT "5 ["; q(1).f; "] ["; q(11).f; "]"
fa(2) = "pq": fa(12) = "rs"
i = 2: s = fa(i) + STR$(GI(i)): PRINT "6 "; s
i = 2: s = STR$(GI(i)) + fa(i): PRINT "7 "; s
tr = "": s = fa(T(2)) + TS(3): PRINT "8 "; tr; " "; s
i = 2: Show fa(i), GI(i): PRINT "9 ["; fa(2); "] ["; fa(12); "]"
i = 2: Show q(i).f, GI(i): PRINT "10 ["; q(2).f; "]"
SYSTEM

FUNCTION T% (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    T% = n
END FUNCTION

FUNCTION TS$ (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    TS$ = CHR$(64 + n)
END FUNCTION

FUNCTION GI% (v AS INTEGER)
    v = v + 10
    GI% = 7
END FUNCTION

SUB Show (a AS STRING, n AS INTEGER)
    PRINT "["; a; "]"; n;
    a = a + "!"
END SUB
