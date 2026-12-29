' Keyboard INPUT and LINE INPUT into an array element whose subscripts call a FUNCTION: the order of evaluation (docs/adr/1822-element-address-last.md)
'< 11
'< 12,13
'< four
'< five
'< 16
'< six,17
'< seven
'< 1.5,eight
'< 2,19
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
    w(4) AS LONG
END TYPE
DIM SHARED lg$
REDIM SHARED a(300) AS LONG, d(300) AS DOUBLE, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
v = 0: CALL fill: INPUT a(f(5)): CALL show
v = 0: CALL fill: INPUT a(f(5)), a(f(6)): CALL show
v = 0: CALL fill: INPUT s(f(5)): CALL show
v = 0: CALL fill: LINE INPUT s(f(5)): CALL show
v = 0: CALL fill: INPUT r(f(3)).n: CALL show
v = 0: CALL fill: INPUT r(f(3)).s, r(f(4)).w(f(2)): CALL show
v = 0: CALL fill: INPUT x(f(2)): CALL show
v = 0: CALL fill: INPUT d(f(5)), s(f(6)): CALL show
v = 0: CALL fill: INPUT v, a(f(v + 5)): CALL show
SYSTEM
SUB fill
    REDIM a(300) AS LONG, d(300) AS DOUBLE, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
    FOR i = 0 TO 300: a(i) = i: d(i) = i: s(i) = "s" + STR$(i): x(i) = "x" + STR$(i): r(i).n = i: r(i).s = "r" + STR$(i): NEXT
    lg$ = ""
END SUB
SUB show
    PRINT "f"; lg$; ":"; a(5); a(6); a(7); d(5); s(5); ","; s(6); ","; x(2); ","; r(3).n; r(3).s; r(4).w(2)
END SUB
FUNCTION f (n)
    lg$ = lg$ + STR$(n)
    f = n
END FUNCTION
