' _DEFINE ... AS STRING * n: SUB parameters and FUNCTION results whose names get the type from the letter
$CONSOLE:ONLY
_DEFINE P AS STRING * 3
DIM v AS STRING, fx AS STRING * 5, w AS STRING * 2
v = "wxyzwxyz"
fx = "12345"
w = "ab"
PRINT "literal"
p1 "abcdefgh"
PRINT "variable string"
p1 v
PRINT "fixed string"
p1 fx
p1 w
PRINT "expression"
p1 v + "!"
PRINT "back in the caller"; v
PRINT "result"
pr = pf("abcdefgh")
PRINT "["; pr; "]"; LEN(pr)
PRINT "["; pf("a"); "]"; LEN(pf("a"))
v = pf("abcdefgh")
PRINT "["; v; "]"; LEN(v)
PRINT "["; pz$("abcdefgh"); "]"; LEN(pz$("abcdefgh"))
PRINT "["; pfv("abcdefgh"); "]"; LEN(pfv("abcdefgh"))
PRINT "["; LEFT$(pf("abcdefgh"), 5); "]"
SYSTEM

SUB p1 (pa)
    PRINT "["; pa; "]"; LEN(pa)
    pa = "QQ"
    PRINT "["; pa; "]"; LEN(pa)
END SUB

FUNCTION pf (x AS STRING)
    pf = x
END FUNCTION

FUNCTION pz$ (x AS STRING)
    pz$ = x
END FUNCTION

FUNCTION pfv (x AS STRING)
    DIM r AS STRING
    r = x
    pfv = r
END FUNCTION
