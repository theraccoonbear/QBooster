' SWAP of array elements: numeric, STRING and STRING * n arrays, with variables, across arrays, multi-dimensional, dynamic and in a SUB
$CONSOLE:ONLY
DIM a(1 TO 5) AS LONG, i AS INTEGER
FOR i = 1 TO 5: a(i) = i * 10: NEXT
SWAP a(1), a(5): SWAP a(2), a(4)
FOR i = 1 TO 5: PRINT a(i);: NEXT: PRINT
DIM v AS LONG
v = -1: SWAP v, a(3): PRINT v; a(3)
SWAP a(3), v: PRINT v; a(3)
i = 2: SWAP a(i), a(i + 1): PRINT a(2); a(3)
DIM d(3) AS DOUBLE, e(3) AS DOUBLE
d(0) = 1.5: e(3) = 2.5: SWAP d(0), e(3): PRINT d(0); e(3)
DIM m(2, 3) AS INTEGER
m(1, 2) = 12: m(2, 1) = 21: SWAP m(1, 2), m(2, 1): PRINT m(1, 2); m(2, 1)
DIM s(3) AS STRING
s(0) = "zero": s(3) = "three": SWAP s(0), s(3): PRINT s(0); " "; s(3)
DIM t AS STRING
t = "plain": SWAP t, s(1): PRINT "["; t; "] ["; s(1); "]"
DIM fx(2) AS STRING * 3
fx(0) = "abc": fx(2) = "z": SWAP fx(0), fx(2): PRINT "["; fx(0); "] ["; fx(2); "]"
t = "longer": SWAP fx(1), t: PRINT "["; fx(1); "]"; LEN(t); ASC(t, 1)
s(2) = "xy": SWAP s(2), fx(0): PRINT "["; s(2); "] ["; fx(0); "]"
REDIM dy(4) AS SINGLE
dy(1) = 0.5: dy(4) = 4.5: SWAP dy(1), dy(4): PRINT dy(1); dy(4)
REDIM ds(2) AS STRING
ds(0) = "dyn": ds(2) = "amic": SWAP ds(2), ds(0): PRINT ds(0); ds(2)
Reverse a()
FOR i = 1 TO 5: PRINT a(i);: NEXT: PRINT
DIM ub(1) AS _UNSIGNED _BYTE
ub(0) = 7: ub(1) = 250: SWAP ub(0), ub(1): PRINT ub(0); ub(1)
SYSTEM

SUB Reverse (x() AS LONG)
    DIM lo AS LONG, hi AS LONG
    lo = LBOUND(x): hi = UBOUND(x)
    DO WHILE lo < hi
        SWAP x(lo), x(hi)
        lo = lo + 1: hi = hi - 1
    LOOP
END SUB
