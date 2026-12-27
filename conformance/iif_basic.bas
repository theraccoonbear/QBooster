' _IIF: the chosen branch only, numeric and string results, mixed types
$CONSOLE:ONLY
DIM SHARED calls AS LONG
DIM a AS LONG, d AS DOUBLE, s AS STRING
a = 5
PRINT _IIF(a > 3, 10, 20)
PRINT _IIF(a < 3, 10, 20)
PRINT _IIF(-1, 1, 2); _IIF(0, 1, 2)
PRINT _IIF(a, "yes", "no")
PRINT _IIF(0, "yes", "no")
PRINT LEN(_IIF(a > 3, "", "abc"))
PRINT _IIF(a > 3, 1.5, 2)
PRINT _IIF(a < 3, 1, 2.5)
PRINT _IIF(a > 3, 1, 2#)
PRINT _IIF(a > 3, 7, 2.25#)
PRINT _IIF(a > 3, 7&&, 2)
PRINT _IIF(a > 3, 1.5!, 7&&)
PRINT _IIF(a > 3, 5, 2) / 2
PRINT _IIF(a > 3, 100000, 2.5!) * 100000
d = _IIF(a > 3, 1 / 3, 2)
PRINT d
s = _IIF(a > 3, "left", "right") + "!"
PRINT s
PRINT _IIF(a > 3, _IIF(a > 4, "a", "b"), "c")
PRINT _IIF(1.5, "x", "y"); _IIF(0.0, "x", "y")
PRINT _IIF(a > 3 AND a < 9, a * 2, a * 3)
PRINT _IIF(a > 3, _IIF(a > 9, 1, 2), 3)
PRINT calls
PRINT _IIF(a > 3, bump(1), bump(2))
PRINT calls
PRINT _IIF(a < 3, bump(1), bump(2))
PRINT calls
PRINT _IIF(bump(0), 1, 2)
PRINT calls
PRINT _IIF(a > 3, "A" + STR$(bump(5)), "B" + STR$(bump(6)))
PRINT calls
SYSTEM

FUNCTION bump& (v AS LONG)
    calls = calls + 1
    bump& = v
END FUNCTION
