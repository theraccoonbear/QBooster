' STRING * n parameter lengths: a CONST (a float CONST rounds to even, an expression of CONSTs), two parameters of different n, a DECLARE SUB whose n differs from the definition
$CONSOLE:ONLY
CONST A = 2.5
CONST B = 3.5
CONST C = 1 + 2
DECLARE SUB later (x AS STRING * 3)
DECLARE SUB wider (x AS STRING * 3)
DECLARE SUB plain (x AS STRING * 3)
later "ab"
wider "ab"
plain "ab"
lens "abcdefgh", "abcdefgh", "abcdefgh", "abcdefgh"
DIM fx AS STRING * 6
fx = "123456"
lens fx, fx, fx, fx
PRINT "["; fx; "]"
SYSTEM

SUB lens (p AS STRING * A, q AS STRING * B, r AS STRING * C, s AS STRING * 7)
    PRINT LEN(p); LEN(q); LEN(r); LEN(s)
    PRINT "["; p; "]["; q; "]["; r; "]["; s; "]"
    p = "xxxxxxxxxx"
END SUB

SUB later (x AS STRING * 3)
    PRINT "later"; LEN(x)
END SUB

SUB wider (x AS STRING * 4)
    PRINT "wider"; LEN(x)
END SUB

SUB plain (x AS STRING)
    PRINT "plain"; LEN(x)
END SUB
