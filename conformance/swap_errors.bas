' SWAP with an out-of-range subscript under ON ERROR: error 9, and the swap is made with element 0 in its place
$CONSOLE:ONLY
TYPE R
    n AS LONG
    s AS STRING
END TYPE
ON ERROR GOTO handler
DIM a(3) AS LONG, s(3) AS STRING, v AS LONG, t AS STRING, i AS INTEGER
FOR i = 0 TO 3: a(i) = i + 100: s(i) = "s" + LTRIM$(STR$(i)): NEXT
v = -1: SWAP a(7), v: PRINT "1"; v; a(0); a(3)
v = -2: SWAP v, a(-1): PRINT "2"; v; a(0)
SWAP a(9), a(2): PRINT "3"; a(0); a(2)
t = "tee": SWAP s(5), t: PRINT "4 "; t; " "; s(0)
t = "two": SWAP t, s(8): PRINT "5 "; t; " "; s(0)
DIM r(2) AS R, x AS R
r(0).n = 1: r(0).s = "r0": x.n = 2: x.s = "x"
SWAP r(5), x: PRINT "6"; x.n; x.s; r(0).n; r(0).s
SWAP r(4).n, v: PRINT "7"; v; r(0).n
DIM b(2) AS LONG
b(0) = 50: SWAP a(1), b(3): PRINT "8"; a(1); b(0)
DIM f(1) AS STRING * 2
f(0) = "f0": t = "long": SWAP f(4), t: PRINT "9 "; t; " "; f(0)
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT
