' Whole TYPE assignment between subscripted elements: qb64pe copies in parts, re-evaluating the subscripts for each part (issue #138)
$CONSOLE:ONLY
' T appends its argument to tr$. The order and count of the digits is what qb64pe 4.5.0
' (g++ x86-64, -O0) prints; see docs/adr/1129-operand-evaluation-order.md.
TYPE PL
    x AS INTEGER
    y AS LONG
END TYPE
TYPE P1
    x AS INTEGER
    s AS STRING
END TYPE
TYPE P2
    s AS STRING
    x AS INTEGER
END TYPE
TYPE P3
    a AS INTEGER
    s AS STRING
    b AS INTEGER
    t AS STRING
    c AS INTEGER
END TYPE
TYPE PF
    x AS INTEGER
    f AS STRING * 4
    y AS INTEGER
END TYPE
TYPE PA
    x AS INTEGER
    v(2) AS INTEGER
END TYPE
TYPE PN
    x AS INTEGER
    n AS P1
    y AS INTEGER
END TYPE
TYPE PO
    s AS STRING
END TYPE
TYPE PM
    x AS INTEGER
    n AS PL
    y AS INTEGER
END TYPE
TYPE PS
    s AS STRING
    n AS PL
    t AS STRING
END TYPE
TYPE PX
    x AS INTEGER
    n AS P2
    y AS INTEGER
END TYPE
TYPE PY
    n AS P1
END TYPE
TYPE PZ
    n AS P3
    s AS STRING
END TYPE
TYPE PR
    x AS INTEGER
    n(1) AS P1
    y AS INTEGER
END TYPE
DIM SHARED tr AS STRING
DIM qm(5) AS PM, qs(5) AS PS, qx(5) AS PX, qy(5) AS PY, qz(5) AS PZ, qr(5) AS PR
DIM ql(5) AS PL, q1(5) AS P1, q2(5) AS P2, q3(5) AS P3, qf(5) AS PF, qa(5) AS PA, qn(5) AS PN, qo(5) AS PO
DIM pl AS PL, p1 AS P1, p2 AS P2, p3 AS P3, pf AS PF, pa AS PA, pn AS PN, po AS PO
DIM z(5) AS INTEGER

tr = "": ql(T(1)) = ql(T(2)): PRINT "plain "; tr
tr = "": q1(T(1)) = q1(T(2)): PRINT "str-last "; tr
tr = "": q2(T(1)) = q2(T(2)): PRINT "str-first "; tr
tr = "": q3(T(1)) = q3(T(2)): PRINT "two-str "; tr
tr = "": qf(T(1)) = qf(T(2)): PRINT "fixstr "; tr
tr = "": qa(T(1)) = qa(T(2)): PRINT "array-elem "; tr
tr = "": qn(T(1)) = qn(T(2)): PRINT "nested "; tr
tr = "": qo(T(1)) = qo(T(2)): PRINT "only-str "; tr
tr = "": qm(T(1)) = qm(T(2)): PRINT "nested-plain "; tr
tr = "": qs(T(1)) = qs(T(2)): PRINT "str-nested-plain-str "; tr
tr = "": qx(T(1)) = qx(T(2)): PRINT "nested-str-first "; tr
tr = "": qy(T(1)) = qy(T(2)): PRINT "only-nested "; tr
tr = "": qz(T(1)) = qz(T(2)): PRINT "nested-then-str "; tr
tr = "": qr(T(1)) = qr(T(2)): PRINT "nested-array "; tr
tr = "": qn(T(1)).n = qn(T(2)).n: PRINT "nested-elem "; tr
tr = "": pn.n = qn(T(2)).n: PRINT "nested-elem-from-elem "; tr
tr = "": qn(T(1)).n = pn.n: PRINT "nested-elem-from-var "; tr
tr = "": p1 = q1(T(2)): PRINT "var-from-elem "; tr
tr = "": q1(T(1)) = p1: PRINT "elem-from-var "; tr
tr = "": p3 = q3(T(2)): PRINT "var-from-elem-2str "; tr
tr = "": q3(T(1)) = p3: PRINT "elem-from-var-2str "; tr
tr = "": pl = ql(T(2)): PRINT "plain-var-from-elem "; tr
tr = "": ql(T(1)) = pl: PRINT "plain-elem-from-var "; tr
tr = "": qo(T(1)) = po: PRINT "only-str-from-var "; tr
tr = "": q1(T(1) + T(1)) = q1(T(2) + T(1)): PRINT "sum "; tr
tr = "": q1(z(T(1))) = q1(z(T(2))): PRINT "nested-sub "; tr
tr = "": q1(1) = q1(2): PRINT "consts "; tr
tr = "": q1(T(1)) = q1(2): PRINT "target-only "; tr
tr = "": q1(1) = q1(T(2)): PRINT "source-only "; tr
tr = "": q3(T(1)) = q3(2): PRINT "target-only-2str "; tr
tr = "": q3(1) = q3(T(2)): PRINT "source-only-2str "; tr
tr = "": ql(T(1)) = ql(2): PRINT "target-only-plain "; tr
tr = "": ql(1) = ql(T(2)): PRINT "source-only-plain "; tr
SYSTEM

FUNCTION T% (n AS INTEGER)
    tr = tr + LTRIM$(STR$(n))
    T% = n
END FUNCTION
