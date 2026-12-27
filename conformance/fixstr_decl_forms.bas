' STRING * n declaration spellings with uses: DIM AS list, two dimensions, REDIM and REDIM _PRESERVE, STATIC in a SUB, a CONST expression length, a TYPE element, each padded, cut, compared, measured, printed and passed by reference
$CONSOLE:ONLY
CONST N = 2
CONST M = N * 2 + 1
TYPE T
    s AS STRING * M
    n AS INTEGER
END TYPE
DIM AS STRING * 3 a, b
DIM c(1 TO 2, 0 TO 1) AS STRING * N
DIM AS STRING * M d(1)
DIM t AS T, ts(1) AS T
REDIM r(2) AS STRING * N
a = "x"
b = "abcdef"
PRINT "["; a; "]["; b; "]"; LEN(a); LEN(b); a < b; a = "x  "; b = "abc"
c(1, 0) = "p"
c(2, 1) = "qrs"
PRINT "["; c(1, 0); "]["; c(2, 1); "]"; LEN(c(1, 1)); c(1, 1) = ""
d(1) = "12"
PRINT "["; d(1); "]"; LEN(d(1))
t.s = "toolong"
ts(1).s = "ab"
PRINT "["; t.s; "]["; ts(1).s; "]"; LEN(t.s); LEN(ts(1))
r(1) = "keep"
REDIM _PRESERVE r(4) AS STRING * N
r(4) = "z"
PRINT "["; r(1); "]["; r(2); "]["; r(4); "]"
touch a
touch c(1, 0)
touch t.s
PRINT "["; a; "]["; c(1, 0); "]["; t.s; "]"
st
st
SYSTEM

SUB touch (x AS STRING * 3)
    PRINT "in["; x; "]"; LEN(x)
    x = "###"
END SUB

SUB st
    STATIC k AS STRING * 4
    DIM AS STRING * 2 l
    PRINT "["; k; "]["; l; "]"; LEN(k); LEN(l)
    k = k + "ab"
    l = "xyz"
END SUB
