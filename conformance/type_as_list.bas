' AS type element-list in a TYPE: scalars, arrays, STRING * n, _UNSIGNED and TYPE elements, mixed with name AS type lines
$CONSOLE:ONLY
TYPE inner
    AS INTEGER a, b
END TYPE
TYPE rec
    AS LONG x, y(2), z
    id AS _BYTE
    AS STRING * 3 tag, codes(1 TO 2)
    AS _UNSIGNED INTEGER u, v(1)
    AS _UNSIGNED _BYTE ub
    AS DOUBLE d
    AS SINGLE s, s2
    AS _INTEGER64 q
    AS inner i1, i2(1)
END TYPE
DIM r AS rec, rs(1) AS rec
r.x = 1: r.y(2) = 2: r.z = 3: r.id = -4: r.tag = "abcd": r.codes(2) = "e"
r.u = 65535: r.v(1) = 5: r.ub = 255: r.d = 0.5: r.s = 1.25: r.s2 = 2: r.q = -6
r.i1.a = 7: r.i1.b = 8: r.i2(1).b = 9
rs(1) = r
PRINT rs(1).x; rs(1).y(2); rs(1).z; rs(1).id; "["; rs(1).tag; "]["; rs(1).codes(2); "]["; rs(1).codes(1); "]"
PRINT rs(1).u; rs(1).v(1); rs(1).ub; rs(1).d; rs(1).s; rs(1).s2; rs(1).q
PRINT rs(1).i1.a; rs(1).i1.b; rs(1).i2(1).b; rs(1).i2(0).a
PRINT LEN(r.tag); LEN(r.codes(1))
SYSTEM
