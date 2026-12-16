' Arrays of STRING * n: NULs at the start, assignment truncates or pads, comparison, LEN, two dimensions, CONST length, REDIM, ERASE (static and dynamic), SHARED and SUB-local arrays, elements passed to a SUB (also in parentheses) and to string functions, MID$ on an element, a subscript out of range
$CONSOLE:ONLY
CONST W = 5
DIM a(2) AS STRING * 4, g(1 TO 2, 0 TO 1) AS STRING * 2, c(1) AS STRING * W
DIM SHARED sh(1) AS STRING * 3
DIM n AS INTEGER
REDIM d(1) AS STRING * 3
ON ERROR GOTO bad

PRINT LEN(a(0)); ASC(a(0)); ASC(a(0), 4); a(0) = STRING$(4, 0)
a(0) = "ab": a(1) = "abcdefg": a(2) = ""
PRINT "["; a(0); "]["; a(1); "]["; a(2); "]"; LEN(a(1))
PRINT a(0) = "ab"; a(0) = "ab  "; a(1) > a(0); a(0) + a(1)
g(1, 0) = "xyz": g(2, 1) = "q"
PRINT "["; g(1, 0); "]["; g(2, 1); "]["; g(1, 1); "]"; LEN(g(2, 0)); LBOUND(g, 1); UBOUND(g, 2)
c(1) = "12345678"
PRINT "["; c(1); "]"; LEN(c(0))
PRINT UCASE$(a(0)); INSTR(a(1), "c"); RIGHT$(a(1), 2); MID$(c(1), 2, 3)

PRINT "MID$"
MID$(a(1), 2) = "XYZWV"
PRINT "["; a(1); "]"
MID$(a(0), 1, 1) = "Q"
PRINT "["; a(0); "]"

PRINT "REDIM and ERASE"
d(0) = "abc": d(1) = "de"
REDIM d(2) AS STRING * 3
PRINT ASC(d(0)); "["; d(2); "]"; UBOUND(d)
d(2) = "zz"
ERASE d
n = UBOUND(d)
a(2) = "full"
ERASE a
PRINT ASC(a(2)); LEN(a(2))

PRINT "SUB"
sh(0) = "abc"
Show
Change a(1)
PRINT "["; a(1); "]"
Change (a(2))
PRINT "["; a(2); "]"
n = 1
Change g(n + 1, 1)
PRINT "["; g(2, 1); "]"
Locals
Locals

PRINT "out of range"
a(0) = "keep"
a(3) = "zzzz"
PRINT "["; a(0); "]"
PRINT "END"
SYSTEM

bad:
PRINT "error"; ERR
RESUME NEXT

SUB Show
    PRINT "["; sh(0); "]["; sh(1); "]"; LEN(sh(1))
END SUB

SUB Change (s AS STRING)
    PRINT "in ["; s; "]"; LEN(s)
    s = s + "+tail"
    PRINT "now ["; s; "]"
END SUB

SUB Locals
    DIM l(1) AS STRING * 2
    PRINT ASC(l(1));
    l(1) = "hi"
    PRINT "["; l(1); "]"
END SUB
