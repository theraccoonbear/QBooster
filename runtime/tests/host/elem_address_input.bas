' host handshake: keyboard INPUT and LINE INPUT into an element of an array that a FUNCTION in its subscripts resizes; qb64pe stores into freed memory there (docs/adr/1822-element-address-last.md; the check that matters is the run with --sanitize address,undefined)
' host: --pipe --feed 0 11\n12,13\nfour\nfive\n16\nsix,17\nseven\n1.5,eight\n2,19\n11\n12,13\nfour\nfive\n16\nsix,17\nseven\n1.5,eight\n2,19\n11\n12,13\nfour\nfive\n16\nsix,17\nseven\n1.5,eight\n2,19\n --stop-after 100000
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
    w(4) AS LONG
END TYPE
DIM SHARED how, lg$
REDIM SHARED a(300) AS LONG, d(300) AS DOUBLE, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
FOR how = 1 TO 3
    PRINT "how"; how
    v = 0: CALL fill: INPUT a(f(5)): CALL show
    v = 0: CALL fill: INPUT a(f(5)), a(f(6)): CALL show
    v = 0: CALL fill: INPUT s(f(5)): CALL show
    v = 0: CALL fill: LINE INPUT s(f(5)): CALL show
    v = 0: CALL fill: INPUT r(f(3)).n: CALL show
    v = 0: CALL fill: INPUT r(f(3)).s, r(f(4)).w(f(2)): CALL show
    v = 0: CALL fill: INPUT x(f(2)): CALL show
    v = 0: CALL fill: INPUT d(f(5)), s(f(6)): CALL show
    v = 0: CALL fill: INPUT v, a(f(v + 5)): CALL show
NEXT
SYSTEM
SUB fill
    REDIM a(300) AS LONG, d(300) AS DOUBLE, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
    FOR i = 0 TO 300: a(i) = i: d(i) = i: s(i) = "s" + STR$(i): x(i) = "x" + STR$(i): r(i).n = i: r(i).s = "r" + STR$(i): NEXT
    lg$ = ""
END SUB
SUB show
    PRINT "f"; lg$; ":"; a(5); a(6); a(7); d(5); s(5); ","; s(6); ","; x(2); ","; r(3).n; r(3).s; r(4).w(2)
END SUB
SUB resize
    SELECT CASE how
        CASE 1: REDIM _PRESERVE a(400) AS LONG, d(400) AS DOUBLE, s(400) AS STRING, x(400) AS STRING * 5, r(400) AS t
        CASE 2: REDIM _PRESERVE a(100) AS LONG, d(100) AS DOUBLE, s(100) AS STRING, x(100) AS STRING * 5, r(100) AS t
        CASE 3: REDIM a(400) AS LONG, d(400) AS DOUBLE, s(400) AS STRING, x(400) AS STRING * 5, r(400) AS t
    END SELECT
END SUB
FUNCTION f (n)
    lg$ = lg$ + STR$(n): CALL resize
    f = n
END FUNCTION
