' A whole TYPE value assigned where a subscript calls a FUNCTION that resizes the array: each part from and to the array as it is after the call (docs/adr/1822-element-address-last.md)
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
TYPE q
    n AS LONG
    d AS DOUBLE
END TYPE
REDIM SHARED r(0) AS t, p(0) AS q
DIM SHARED cnt, how
DIM v AS t, u AS q
FOR how = 1 TO 3
    PRINT "how"; how
    CALL fill: p(1) = p(f(2)): CALL show("p(1) = p(f(2))")
    CALL fill: r(1) = r(f(2)): CALL show("r(1) = r(f(2))")
    CALL fill: v = r(f(2)): PRINT v.n; v.s;: CALL show("v = r(f(2)): PRINT v.n; v.s;")
    CALL fill: v.n = 9: v.s = "nine": r(f(1)) = v: CALL show("v.n = 9: v.s = 'nine': r(f(1)) = v")
    CALL fill: u = p(f(2)): PRINT u.n;: CALL show("u = p(f(2)): PRINT u.n;")
    CALL fill: v = r(3): v.n = 7: r(f(3)) = v: CALL show("v = r(3): v.n = 7: r(f(3)) = v")
    CALL fill: u.n = 5: u.d = .5: p(f(3)) = u: CALL show("u.n = 5: u.d = .5: p(f(3)) = u")
NEXT
SYSTEM
SUB fill
    REDIM r(300) AS t, p(300) AS q
    FOR i = 0 TO 300
        r(i).n = i: r(i).s = "r" + STR$(i): r(i).f = "f" + STR$(i): r(i).m(2).k = i * 2: r(i).m(2).s = "m" + STR$(i): r(i).w(3) = -i
        p(i).n = i: p(i).d = i + .25
    NEXT
    cnt = 0
END SUB
SUB resize
    cnt = cnt + 1
    SELECT CASE how
        CASE 1 ' more elements
            REDIM _PRESERVE r(400 + cnt) AS t, p(400 + cnt) AS q
        CASE 2 ' fewer
            REDIM _PRESERVE r(100 + cnt) AS t, p(100 + cnt) AS q
        CASE 3 ' new ones
            REDIM r(400 + cnt) AS t, p(400 + cnt) AS q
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
    PRINT l$; cnt; r(1).n; r(1).s; r(1).f; r(1).m(2).k; r(1).m(2).s; r(1).w(3); r(3).n; r(3).s; p(1).n; p(1).d; p(3).n; p(3).d
END SUB
