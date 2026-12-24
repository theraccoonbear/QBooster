' _IIF: operands that are array elements, TYPE fields, fixed-length strings, calls and other builtins; _IIF inside conditions, arguments and other operators
$CONSOLE:ONLY
TYPE P
    n AS LONG
    t AS STRING * 4
    r AS DOUBLE
END TYPE
DIM p AS P, arr(1 TO 3) AS INTEGER, sa(2) AS STRING, fx AS STRING * 3
DIM x AS LONG, u AS STRING
p.n = 7: p.t = "abcdef": p.r = 0.25
arr(1) = 10: arr(2) = 20: arr(3) = 30
sa(0) = "zero": sa(1) = "one": sa(2) = "two"
fx = "wxyz"
x = 2
PRINT _IIF(x = 2, arr(x), arr(x + 1))
PRINT _IIF(x = 3, arr(x), arr(x - 1))
PRINT _IIF(x = 2, p.n, p.r); _IIF(x = 3, p.n, p.r)
PRINT "["; _IIF(x = 2, p.t, "none"); "]"; LEN(_IIF(x = 2, p.t, "none"))
PRINT "["; _IIF(x = 3, p.t, fx); "]"; LEN(_IIF(x = 3, p.t, fx))
PRINT _IIF(x = 2, sa(x), sa(0)); " "; _IIF(x = 1, sa(x), sa(0))
u = _IIF(x = 2, UCASE$(sa(1)), LCASE$("ABC"))
PRINT u
u = _IIF(x = 3, "q", STRING$(3, "z")) + _IIF(x = 2, "!", "?")
PRINT u
IF _IIF(x = 2, 5, 0) THEN PRINT "if true" ELSE PRINT "if false"
IF _IIF(x = 3, 5, 0) THEN PRINT "if true" ELSE PRINT "if false"
IF _IIF(x = 2, "a", "b") = "a" THEN PRINT "string compare"
PRINT _IIF(x = 2, 1, 2) + _IIF(x = 3, 1, 2) * 10
PRINT -_IIF(x = 2, 1, 2); NOT _IIF(x = 2, 0, -1)
PRINT _IIF(_IIF(x = 2, 0, -1), "t", "f")
PRINT _IIF(x = 2 _ANDALSO arr(x) = 20, "both", "not both")
PRINT _IIF(x = 3 _ORELSE arr(x) = 20, "either", "neither")
PRINT _IIF(x = 2, _IIF(x = 3, 1, 2), _IIF(x = 2, 3, 4))
PRINT _IIF(x = 2, LEN("abc"), ASC("z")) * 2
PRINT _IIF(x = 2, INT(7.8), FIX(-7.8)); _IIF(x = 3, INT(7.8), FIX(-7.8))
PRINT _IIF(x = 2, SQR(16), 0)
PRINT _IIF(x = 2, _MAX(3, 4), _MIN(3, 4))
PRINT _IIF(x = 2, MID$("hello", 2, 3), RIGHT$("hello", 2))
arr(_IIF(x = 2, 1, 3)) = 99
PRINT arr(1); arr(3)
PRINT UBOUND(arr) + _IIF(x = 2, 100, 200)
PRINT STR$(_IIF(x = 2, 1.5, 3))
PRINT SPACE$(_IIF(x = 2, 2, 5)); "|"
PRINT show$(_IIF(x = 2, "A", "B")); show$(_IIF(x = 3, "A", "B"))
PRINT add(_IIF(x = 2, 1, 2), _IIF(x = 3, 10, 20))
sw
SYSTEM

FUNCTION show$ (s AS STRING)
    show$ = "<" + s + ">"
END FUNCTION

FUNCTION add& (a AS LONG, b AS LONG)
    add& = a + b
END FUNCTION

SUB sw
    DIM n AS LONG
    n = 4
    PRINT _IIF(n > 3, n * 2, n * 3)
    n = _IIF(n > 3, n - 1, n + 1)
    PRINT n
END SUB
