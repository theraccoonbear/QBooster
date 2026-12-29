' The address of an array element that a statement stores into is taken after the last FUNCTION call, which can resize the array: strings (docs/adr/1822-element-address-last.md)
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
REDIM SHARED s(0) AS STRING, x(0) AS STRING * 5, r(0) AS t
DIM SHARED cnt, how
ON ERROR GOTO h
FOR how = 1 TO 3
    PRINT "how"; how
    CALL fill: x(5) = g$(5): CALL show("x(5) = g$(5)")
    CALL fill: x(f(5)) = g$(5): CALL show("x(f(5)) = g$(5)")
    CALL fill: x(f(5)) = "new": CALL show("x(f(5)) = 'new'")
    CALL fill: MID$(x(5), 2) = g$(1): CALL show("MID$(x(5), 2) = g$(1)")
    CALL fill: MID$(x(5), f(2), f(1)) = "zz": CALL show("MID$(x(5), f(2), f(1)) = 'zz'")
    CALL fill: LSET x(1) = g$(2): CALL show("LSET x(1) = g$(2)")
    CALL fill: RSET x(1) = g$(2): CALL show("RSET x(1) = g$(2)")
    CALL fill: r(3).f = g$(5): CALL show("r(3).f = g$(5)")
    CALL fill: CALL five(x(5), f(1)): CALL show("CALL five(x(5), f(1))")
    CALL fill: s(5) = g$(5): CALL show("s(5) = g$(5)")
    CALL fill: s(5) = s(5) + g$(5): CALL show("s(5) = s(5) + g$(5)")
    CALL fill: s(f(5)) = g$(5): CALL show("s(f(5)) = g$(5)")
    CALL fill: s(f(5)) = "new": CALL show("s(f(5)) = 'new'")
    CALL fill: s(f(5)) = s(2): CALL show("s(f(5)) = s(2)")
    CALL fill: MID$(s(5), 2) = g$(1): CALL show("MID$(s(5), 2) = g$(1)")
    CALL fill: MID$(s(5), f(2), f(1)) = "zz": CALL show("MID$(s(5), f(2), f(1)) = 'zz'")
    CALL fill: LSET s(1) = g$(2): CALL show("LSET s(1) = g$(2)")
    CALL fill: RSET s(1) = g$(2): CALL show("RSET s(1) = g$(2)")
    CALL fill: r(3).s = g$(5): CALL show("r(3).s = g$(5)")
    CALL fill: r(f(3)).s = g$(5): CALL show("r(f(3)).s = g$(5)")
    CALL fill: r(3).m(f(2)).s = "new": CALL show("r(3).m(f(2)).s = 'new'")
    CALL fill: SELECT CASE s(1): CASE g$(1): PRINT 1;: CASE ELSE: PRINT 2;: END SELECT: CALL show("SELECT CASE s(1): CASE g$(1): PRINT 1;: CASE ELSE: PRINT 2;: END SELECT")
    CALL fill: IF s(1) = g$(1) THEN PRINT 3; ELSE PRINT 4;: CALL show("IF s(1) = g$(1) THEN PRINT 3; ELSE PRINT 4;")
    CALL fill: PRINT INSTR(f(1), s(1), g$(1)); INSTR(s(1), g$(1));: CALL show("PRINT INSTR(f(1), s(1), g$(1)); INSTR(s(1), g$(1));")
    CALL fill: PRINT LEFT$(s(1), 4); g$(1); LEFT$(s(2), f(3));: CALL show("PRINT LEFT$(s(1), 4); g$(1); LEFT$(s(2), f(3));")
    CALL fill: s(1) = MID$(s(2), f(1), f(3)): CALL show("s(1) = MID$(s(2), f(1), f(3))")
    CALL fill: CALL five(s(1), f(1)): CALL show("CALL five(s(1), f(1))")
    CALL fill: PRINT USING "&_ ## "; s(1); f(2);: CALL show("PRINT USING '&_ ## '; s(1); f(2);")
    CALL fill: PRINT USING "& &"; s(1); g$(2);: CALL show("PRINT USING '& &'; s(1); g$(2);")
    CALL fill: s(5) = _IIF(f(1), s(2), s(3)) + g$(1): CALL show("s(5) = _IIF(f(1), s(2), s(3)) + g$(1)")
    CALL fill: MID$(s(200), 1) = g$(7): CALL show("MID$(s(200), 1) = g$(7)")
NEXT
SYSTEM
h: PRINT "error"; ERR; : RESUME NEXT
SUB fill
    REDIM s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
    FOR i = 0 TO 300
        s(i) = "s" + STR$(i)
        x(i) = "x" + STR$(i)
        r(i).n = i: r(i).s = "r" + STR$(i): r(i).f = "f" + STR$(i): r(i).m(2).k = i * 2: r(i).m(2).s = "m" + STR$(i): r(i).w(3) = -i
    NEXT
    cnt = 0
END SUB
SUB resize
    cnt = cnt + 1
    SELECT CASE how
        CASE 1 ' more elements
            REDIM _PRESERVE s(400 + cnt) AS STRING, x(400 + cnt) AS STRING * 5, r(400 + cnt) AS t
        CASE 2 ' fewer
            REDIM _PRESERVE s(100 + cnt) AS STRING, x(100 + cnt) AS STRING * 5, r(100 + cnt) AS t
        CASE 3 ' new ones
            REDIM s(400 + cnt) AS STRING, x(400 + cnt) AS STRING * 5, r(400 + cnt) AS t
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
SUB five (p$, m)
    PRINT p$; m; " "; : p$ = p$ + "+": m = m + 1
END SUB
SUB show (l$)
    PRINT l$; cnt; s(1); ","; s(2); ","; s(5); ","; x(1); ","; x(2); ","; x(5); ","; r(3).s; ","; r(3).f; ","; r(3).m(2).s
END SUB
