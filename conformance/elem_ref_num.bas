' The address of an array element that a statement stores into is taken after the last FUNCTION call, which can resize the array: numbers (docs/adr/1822-element-address-last.md)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE inner
    k AS LONG
    s AS STRING
END TYPE
TYPE t
    n AS LONG
    s AS STRING
    f AS STRING * 6
    m(4) AS inner
    w(4) AS LONG
END TYPE
REDIM SHARED a(0) AS LONG, d(0) AS DOUBLE, b(0) AS _BIT * 5, r(0) AS t, by(0) AS _BYTE
REDIM SHARED ui(0) AS _UNSIGNED INTEGER, i6(0) AS _INTEGER64, si(0) AS SINGLE, fl(0) AS _FLOAT, ul(0) AS _UNSIGNED LONG
REDIM SHARED g2(0, 0) AS LONG
DIM SHARED cnt, how
ON ERROR GOTO h
FOR how = 1 TO 3
    PRINT "how"; how
    CALL fill: d(5) = f(55): CALL show("d(5) = f(55)")
    CALL fill: b(5) = f(7): CALL show("b(5) = f(7)")
    CALL fill: a(5) = a(5) + f(5): CALL show("a(5) = a(5) + f(5)")
    CALL fill: a(f(5)) = 33: CALL show("a(f(5)) = 33")
    CALL fill: g2(f(2), 3) = 77: CALL show("g2(f(2), 3) = 77")
    CALL fill: g2(2, f(3)) = 77: CALL show("g2(2, f(3)) = 77")
    CALL fill: r(3).n = f(55): CALL show("r(3).n = f(55)")
    CALL fill: r(f(3)).n = 55: CALL show("r(f(3)).n = 55")
    CALL fill: r(f(3)).n = f(55): CALL show("r(f(3)).n = f(55)")
    CALL fill: r(3).m(f(2)).k = 55: CALL show("r(3).m(f(2)).k = 55")
    CALL fill: r(f(3)).m(f(2)).k = 55: CALL show("r(f(3)).m(f(2)).k = 55")
    CALL fill: r(3).w(f(3)) = 55: CALL show("r(3).w(f(3)) = 55")
    CALL fill: a(5) = r(3).w(f(3)): CALL show("a(5) = r(3).w(f(3))")
    CALL fill: a(5) = r(f(3)).m(f(2)).k: CALL show("a(5) = r(f(3)).m(f(2)).k")
    CALL fill: by(5) = f(55): CALL show("by(5) = f(55)")
    CALL fill: ui(5) = f(55): CALL show("ui(5) = f(55)")
    CALL fill: i6(5) = f(55): CALL show("i6(5) = f(55)")
    CALL fill: si(5) = f(55): CALL show("si(5) = f(55)")
    CALL fill: fl(5) = f(55): CALL show("fl(5) = f(55)")
    CALL fill: ul(5) = f(55): CALL show("ul(5) = f(55)")
    CALL fill: a(5) = f(55) + 1: CALL show("a(5) = f(55) + 1")
    CALL fill: a(5) = -f(55): CALL show("a(5) = -f(55)")
    CALL fill: a(5) = ABS(f(55)): CALL show("a(5) = ABS(f(55))")
    CALL fill: r(3).w(3) = f(55): CALL show("r(3).w(3) = f(55)")
    CALL fill: a(5) = f(5) * f(6): CALL show("a(5) = f(5) * f(6)")
    CALL fill: d(5) = fd#(55) + 1: CALL show("d(5) = fd#(55) + 1")
    CALL fill: a(5) = a(6) + f(5): CALL show("a(5) = a(6) + f(5)")
    CALL fill: a(f(401)) = 7: CALL show("a(f(401)) = 7")
    CALL fill: g2(2, f(11)) = 7: CALL show("g2(2, f(11)) = 7")
    CALL fill: r(200).n = f(7): CALL show("r(200).n = f(7)")
NEXT
SYSTEM
h: PRINT "error"; ERR; : RESUME NEXT
SUB fill
    REDIM a(300) AS LONG, d(300) AS DOUBLE, b(300) AS _BIT * 5, r(300) AS t, by(300) AS _BYTE
    REDIM ui(300) AS _UNSIGNED INTEGER, i6(300) AS _INTEGER64, si(300) AS SINGLE, fl(300) AS _FLOAT, ul(300) AS _UNSIGNED LONG
    REDIM g2(20, 10) AS LONG
    FOR i = 0 TO 300
        a(i) = i
        d(i) = i + .5
        b(i) = i MOD 16
        r(i).n = i: r(i).s = "r" + STR$(i): r(i).f = "f" + STR$(i): r(i).m(2).k = i * 2: r(i).m(2).s = "m" + STR$(i): r(i).w(3) = -i
        by(i) = i AND 63
        ui(i) = i
        i6(i) = i
        si(i) = i + .5
        fl(i) = i + .5
        ul(i) = i
    NEXT
    FOR i = 0 TO 20: FOR j = 0 TO 10: g2(i, j) = i * 100 + j: NEXT: NEXT
    cnt = 0
END SUB
SUB resize
    cnt = cnt + 1
    SELECT CASE how
        CASE 1 ' more elements
            REDIM _PRESERVE a(400 + cnt) AS LONG, d(400 + cnt) AS DOUBLE, b(400 + cnt) AS _BIT * 5, r(400 + cnt) AS t, by(400 + cnt) AS _BYTE
            REDIM _PRESERVE ui(400 + cnt) AS _UNSIGNED INTEGER, i6(400 + cnt) AS _INTEGER64, si(400 + cnt) AS SINGLE, fl(400 + cnt) AS _FLOAT, ul(400 + cnt) AS _UNSIGNED LONG
            REDIM _PRESERVE g2(20, 11 + cnt) AS LONG
        CASE 2 ' fewer
            REDIM _PRESERVE a(100 + cnt) AS LONG, d(100 + cnt) AS DOUBLE, b(100 + cnt) AS _BIT * 5, r(100 + cnt) AS t, by(100 + cnt) AS _BYTE
            REDIM _PRESERVE ui(100 + cnt) AS _UNSIGNED INTEGER, i6(100 + cnt) AS _INTEGER64, si(100 + cnt) AS SINGLE, fl(100 + cnt) AS _FLOAT, ul(100 + cnt) AS _UNSIGNED LONG
            REDIM _PRESERVE g2(20, 9) AS LONG
        CASE 3 ' new ones
            REDIM a(400 + cnt) AS LONG, d(400 + cnt) AS DOUBLE, b(400 + cnt) AS _BIT * 5, r(400 + cnt) AS t, by(400 + cnt) AS _BYTE
            REDIM ui(400 + cnt) AS _UNSIGNED INTEGER, i6(400 + cnt) AS _INTEGER64, si(400 + cnt) AS SINGLE, fl(400 + cnt) AS _FLOAT, ul(400 + cnt) AS _UNSIGNED LONG
            REDIM g2(20, 11 + cnt) AS LONG
    END SELECT
END SUB
FUNCTION f (n)
    CALL resize
    f = n
END FUNCTION
FUNCTION g$ (n)
    CALL resize
    g$ = "g" + STR$(n)
END FUNCTION
SUB show (l$)
    PRINT l$; cnt; a(2); a(5); d(5); b(5); g2(2, 3); r(3).n; r(3).m(2).k; r(3).w(3); by(5); ui(5); i6(5); si(5); fl(5); ul(5)
END SUB
