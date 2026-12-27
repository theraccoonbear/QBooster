' STRING * n parameters of FUNCTIONs: a result built from them, a recursive call, a parameter passed on, a TYPE element and an array element as arguments
$CONSOLE:ONLY
TYPE R
    k AS STRING * 4
    n AS INTEGER
END TYPE
DIM rec AS R, arr(2) AS STRING * 2
rec.k = "abcdefg"
arr(1) = "pq"
PRINT "["; join$("ab", "cd"); "]"
PRINT "["; join$(rec.k, arr(1)); "]"
PRINT "["; join$("abcdefgh", "ij"); "]"
PRINT depth(5, "x")
PRINT total("123456", "7")
PRINT "["; rec.k; "]"
touch rec.k
PRINT "["; rec.k; "]"; LEN(rec.k)
touch arr(1)
PRINT "["; arr(1); "]"
SYSTEM

FUNCTION join$ (a AS STRING * 3, b AS STRING * 2)
    join$ = a + "-" + b + STR$(LEN(a) + LEN(b))
END FUNCTION

FUNCTION depth& (n AS INTEGER, s AS STRING * 2)
    IF n = 0 THEN depth& = LEN(s) ELSE depth& = depth&(n - 1, s) + n
END FUNCTION

FUNCTION total& (a AS STRING * 3, b AS STRING * 3)
    total& = VAL(a) + VAL(b) + LEN(a) * 1000 + sz(a)
END FUNCTION

FUNCTION sz& (z AS STRING * 5)
    sz& = LEN(z)
END FUNCTION

SUB touch (z AS STRING * 2)
    z = "WXYZ"
END SUB
