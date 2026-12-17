' SELECT CASE of a plain variable compares the variable itself at each CASE, so a FUNCTION in a CASE that changes it changes later tests; other selectors are copied once
$CONSOLE:ONLY
DIM SHARED i AS INTEGER, s AS STRING, d AS DOUBLE, f AS STRING * 2, a(2) AS INTEGER
i = 1
SELECT CASE i
    CASE Bump%(5)
        PRINT "int 5"
    CASE 2
        PRINT "int 2"
    CASE ELSE
        PRINT "int else"
END SELECT
i = 1
SELECT CASE i + 0
    CASE Bump%(5)
        PRINT "expr 5"
    CASE 2
        PRINT "expr 2"
    CASE ELSE
        PRINT "expr else"
END SELECT
s = "a"
SELECT CASE s
    CASE NextS$
        PRINT "str same"
    CASE "b"
        PRINT "str b"
    CASE ELSE
        PRINT "str else"
END SELECT
d = 0.5
SELECT CASE d
    CASE IS > Half#
        PRINT "dbl >"
    CASE 1.5
        PRINT "dbl 1.5"
    CASE ELSE
        PRINT "dbl else"
END SELECT
f = "p"
SELECT CASE f
    CASE NextF$
        PRINT "fix same"
    CASE "q "
        PRINT "fix q"
    CASE ELSE
        PRINT "fix else"
END SELECT
a(1) = 1
SELECT CASE a(1)
    CASE BumpA%(5)
        PRINT "elem 5"
    CASE 2
        PRINT "elem 2"
    CASE ELSE
        PRINT "elem else"
END SELECT
SYSTEM

FUNCTION Bump% (n AS INTEGER)
    i = i + 1
    Bump% = n
END FUNCTION

FUNCTION BumpA% (n AS INTEGER)
    a(1) = a(1) + 1
    BumpA% = n
END FUNCTION

FUNCTION NextS$
    s = "b"
    NextS$ = "z"
END FUNCTION

FUNCTION Half#
    d = 1.5
    Half# = 2
END FUNCTION

FUNCTION NextF$
    f = "q"
    NextF$ = "z"
END FUNCTION
