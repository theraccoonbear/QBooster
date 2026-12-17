' SWAP of whole TYPE values (variables, array elements, with strings, fixed strings, array and nested elements) and of TYPE elements
$CONSOLE:ONLY
TYPE Inner
    x AS INTEGER
    y AS SINGLE
END TYPE
TYPE Rec
    n AS LONG
    s AS STRING
    f AS STRING * 3
    arr(2) AS INTEGER
    inr AS Inner
    w AS DOUBLE
END TYPE
TYPE Plain
    a AS LONG
    b AS _BYTE
END TYPE
DIM p AS Rec, q AS Rec
p.n = 1: p.s = "pee": p.f = "pf": p.arr(0) = 10: p.arr(2) = 12: p.inr.x = 5: p.inr.y = 0.5: p.w = 1.25
q.n = 2: q.s = "queue": q.f = "qqq": q.arr(1) = 21: q.inr.x = 6: q.inr.y = 1.5: q.w = 2.25
SWAP p, q
Show p: Show q
' the strings belong to their new owners: changing one leaves the other
p.s = p.s + "!": PRINT p.s; " "; q.s
DIM r(2) AS Rec
r(0) = p: r(2).n = 99: r(2).s = "last": r(1).f = "r1": r(2).f = "r2"
SWAP r(0), r(2)
Show r(0): Show r(2)
SWAP q, r(1)
Show q: Show r(1)
DIM u AS Plain, v AS Plain
u.a = 7: u.b = -7: v.a = 8: v.b = 8: SWAP u, v: PRINT u.a; u.b; v.a; v.b
' elements
SWAP p.n, r(2).n: PRINT p.n; r(2).n
SWAP p.s, r(2).s: PRINT p.s; " "; r(2).s
SWAP p.f, p.s: PRINT "["; p.f; "] ["; p.s; "]"
SWAP p.arr(0), p.arr(1): PRINT p.arr(0); p.arr(1)
SWAP p.inr.x, r(2).inr.x: PRINT p.inr.x; r(2).inr.x
SWAP p.inr.y, r(2).inr.y: PRINT p.inr.y; r(2).inr.y
DIM n AS LONG
n = -100: SWAP n, p.n: PRINT n; p.n
DIM t AS STRING
t = "loose": SWAP r(2).s, t: PRINT t; " "; r(2).s
' a TYPE parameter
SwapRec p, q
Show p: Show q
SYSTEM

SUB Show (z AS Rec)
    PRINT z.n; "["; z.s; "] ["; z.f; "]"; z.arr(0); z.arr(1); z.arr(2); z.inr.x; z.inr.y; z.w
END SUB

SUB SwapRec (x AS Rec, y AS Rec)
    SWAP x, y
END SUB
