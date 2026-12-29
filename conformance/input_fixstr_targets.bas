' INPUT # stores each STRING * n target before it reads the next field: the same variable twice, a target read by a later subscript, and a later subscript that resizes the array (docs/adr/1822-element-address-last.md)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    f AS STRING * 6
END TYPE
DIM SHARED how
DIM x AS STRING * 5, y AS STRING * 5
REDIM SHARED a(300) AS LONG, xs(300) AS STRING * 5, r(300) AS t
OPEN "input_fixstr_targets.txt" FOR OUTPUT AS #1: FOR i = 1 TO 12: PRINT #1, "aa,bb,cc,7": PRINT #1, "21,22,23": NEXT: CLOSE #1
OPEN "input_fixstr_targets.txt" FOR INPUT AS #1
INPUT #1, x, x, y, i: PRINT "same twice ["; x; "] ["; y; "]"; i
INPUT #1, x, i, j: PRINT "number after ["; x; "]"; i; j
INPUT #1, xs(1), xs(1), xs(LEN(xs(1))), i: PRINT "element twice ["; xs(1); "] ["; xs(5); "]"; i
INPUT #1, i, j, k: PRINT i; j; k
INPUT #1, x, xs(ASC(x) - 95), y, i: PRINT "read again ["; x; "] ["; xs(2); "]"; i
INPUT #1, i, j, k
FOR how = 1 TO 2
    REDIM a(300) AS LONG, xs(300) AS STRING * 5, r(300) AS t
    INPUT #1, r(f(3)).f, r(f(4)).f, y, r(f(5)).n: PRINT "members"; how; "["; r(3).f; "] ["; r(4).f; "]"; r(5).n
    INPUT #1, xs(5), a(f(6)), i: PRINT "resized"; how; "["; xs(5); "]"; a(6); i
NEXT
SYSTEM
FUNCTION f (n)
    IF how = 1 THEN REDIM _PRESERVE a(400) AS LONG, xs(400) AS STRING * 5, r(400) AS t ELSE REDIM _PRESERVE a(100) AS LONG, xs(100) AS STRING * 5, r(100) AS t
    f = n
END FUNCTION
