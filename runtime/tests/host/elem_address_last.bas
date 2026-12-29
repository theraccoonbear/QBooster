' host handshake: forms where qb64pe uses the memory of an array that a FUNCTION of the same statement has resized, so that nothing can be blessed: the element is that of the array as it is after the last call (docs/adr/1822-element-address-last.md; the check that matters is the run with --sanitize address,undefined)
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
REDIM SHARED a(0) AS LONG, s(0) AS STRING, x(0) AS STRING * 5, r(0) AS t, p(0) AS q
REDIM SHARED i6(0) AS _INTEGER64, si(0) AS SINGLE, d(0) AS DOUBLE, g2(0, 0) AS LONG
DIM SHARED cnt, how
DIM mm AS _MEM, mb AS _MEM: mb = _MEMNEW(32)
ON ERROR GOTO h
OPEN "elem.txt" FOR OUTPUT AS #1
FOR i = 1 TO 30: PRINT #1, "line": NEXT
CLOSE #1
OPEN "elem.txt" FOR INPUT AS #1: OPEN "elem.bin" FOR BINARY AS #2
FOR how = 1 TO 3
    PRINT "how"; how
    CALL fill: a(5) = f(55): CALL show("a(5) = f(55)")
    CALL fill: a(f(5)) = f(33): CALL show("a(f(5)) = f(33)")
    CALL fill: a(5) = a(f(2)): CALL show("a(5) = a(f(2))")
    CALL fill: a(5) = g2(3, f(2)): CALL show("a(5) = g2(3, f(2))")
    CALL fill: SWAP a(1), a(f(2)): CALL show("SWAP a(1), a(f(2))")
    CALL fill: SWAP a(f(1)), a(2): CALL show("SWAP a(f(1)), a(2)")
    CALL fill: SWAP a(f(1)), a(f(2)): CALL show("SWAP a(f(1)), a(f(2))")
    CALL fill: SWAP r(1).n, a(f(2)): CALL show("SWAP r(1).n, a(f(2))")
    CALL fill: SWAP p(1), p(f(2)): CALL show("SWAP p(1), p(f(2))")
    CALL fill: SWAP r(1), r(f(2)): CALL show("SWAP r(1), r(f(2))")
    CALL fill: p(f(1)) = p(2): CALL show("p(f(1)) = p(2)")
    CALL fill: r(f(1)) = r(2): CALL show("r(f(1)) = r(2)")
    CALL fill: r(f(1)) = r(f(2)): CALL show("r(f(1)) = r(f(2))")
    CALL fill: CALL five("k", a(f(2))): CALL show("CALL five('k', a(f(2)))")
    CALL fill: CALL five(g$(1), a(5)): CALL show("CALL five(g$(1), a(5))")
    CALL fill: CALL five(s(1), a(f(2))): CALL show("CALL five(s(1), a(f(2)))")
    CALL fill: CALL five(r(f(1)).s, r(f(2)).n): CALL show("CALL five(r(f(1)).s, r(f(2)).n)")
    CALL fill: a(5) = a(f(350) - 345): CALL show("a(5) = a(f(350) - 345)")
    CALL fill: x(5) = x(f(2)): CALL show("x(5) = x(f(2))")
    CALL fill: MID$(x(f(5)), 2) = "zz": CALL show("MID$(x(f(5)), 2) = 'zz'")
    CALL fill: SWAP x(1), x(f(2)): CALL show("SWAP x(1), x(f(2))")
    CALL fill: LSET x(f(1)) = "ab": CALL show("LSET x(f(1)) = 'ab'")
    CALL fill: RESTORE: READ x(f(5)): CALL show("RESTORE: READ x(f(5))")
    CALL fill: CALL five(x(f(5)), 1): CALL show("CALL five(x(f(5)), 1)")
    CALL fill: ASC(x(5), f(2)) = 65: CALL show("ASC(x(5), f(2)) = 65")
    CALL fill: s(5) = s(f(2)): CALL show("s(5) = s(f(2))")
    CALL fill: MID$(s(f(5)), 2) = "zz": CALL show("MID$(s(f(5)), 2) = 'zz'")
    CALL fill: SWAP s(1), s(f(2)): CALL show("SWAP s(1), s(f(2))")
    CALL fill: SWAP s(f(1)), s(f(2)): CALL show("SWAP s(f(1)), s(f(2))")
    CALL fill: SWAP r(1).s, s(f(2)): CALL show("SWAP r(1).s, s(f(2))")
    CALL fill: RESTORE: READ s(f(5)): CALL show("RESTORE: READ s(f(5))")
    CALL fill: r(f(3)).s = s(2): CALL show("r(f(3)).s = s(2)")
    CALL fill: ASC(s(5), f(2)) = 65: CALL show("ASC(s(5), f(2)) = 65")
    CALL fill: ASC(s(5)) = f(65): CALL show("ASC(s(5)) = f(65)")
    CALL fill: ASC(s(f(5))) = 65: CALL show("ASC(s(f(5))) = 65")
    CALL fill: mm = _MEM(a(f(2))): PRINT _MEMGET(mm, mm.OFFSET, LONG);: CALL show("mm = _MEM(a(f(2))): PRINT _MEMGET(mm, mm.OFFSET, LONG);")
    CALL fill: _MEMFILL mb, mb.OFFSET, 32, 0 AS _BYTE: _MEMPUT mb, mb.OFFSET, 99 AS LONG: _MEMGET mb, mb.OFFSET, a(f(5)): CALL show("_MEMPUT mb, mb.OFFSET, 99 AS LONG: _MEMGET mb, mb.OFFSET, a(f(5))")
    CALL fill: _MEMPUT mb, mb.OFFSET, a(f(5)): PRINT _MEMGET(mb, mb.OFFSET, LONG);: CALL show("_MEMPUT mb, mb.OFFSET, a(f(5)): PRINT _MEMGET(mb, mb.OFFSET, LONG);")
    CALL fill: i6(5) = fq&&(55): CALL show("i6(5) = fq&&(55)")
    CALL fill: si(5) = fs!(55): CALL show("si(5) = fs!(55)")
    CALL fill: d(5) = fd#(55): CALL show("d(5) = fd#(55)")
    CALL fill: a(5) = (f(55)): CALL show("a(5) = (f(55))")
    CALL fill: _MEMFILL mb, mb.OFFSET, 32, 0 AS _BYTE: PRINT _MEMGET(mb, mb.OFFSET + f(0), LONG);: CALL show("PRINT _MEMGET(mb, mb.OFFSET + f(0), LONG);")
    CALL fill: PRINT _OFFSET(a(f(2))) = _OFFSET(a(2));: CALL show("PRINT _OFFSET(a(f(2))) = _OFFSET(a(2));")
    CALL fill: _MEMFILL mb, mb.OFFSET, 32, 0 AS _BYTE: _MEMFILL mb, mb.OFFSET, 16, a(f(5)): PRINT _MEMGET(mb, mb.OFFSET + 8, LONG);: CALL show("_MEMFILL mb, mb.OFFSET, 16, a(f(5)): PRINT _MEMGET(mb, mb.OFFSET + 8, LONG);")
    CALL fill: s(5) = s(1) + g$(1) + s(2) + g$(2) + s(3): CALL show("s(5) = s(1) + g$(1) + s(2) + g$(2) + s(3)")
    CALL fill: a(f(200)) = f(7): CALL show("a(f(200)) = f(7)")
    CALL fill: a(200) = f(7): CALL show("a(200) = f(7)")
    CALL fill: a(5) = a(f(200)) + a(200): CALL show("a(5) = a(f(200)) + a(200)")
    CALL fill: a(5) = a(f(401)): CALL show("a(5) = a(f(401))")
    CALL fill: x(200) = g$(7): CALL show("x(200) = g$(7)")
    CALL fill: s(200) = g$(7): CALL show("s(200) = g$(7)")
    CALL fill: SWAP a(200), a(f(2)): CALL show("SWAP a(200), a(f(2))")
    CALL fill: INPUT #1, s(1), s(f(5)): CALL show("INPUT #1, s(1), s(f(5))")
    CALL fill: LINE INPUT #1, s(f(5)): CALL show("LINE INPUT #1, s(f(5))")
    CALL fill: LINE INPUT #1, x(f(5)): CALL show("LINE INPUT #1, x(f(5))")
    CALL fill: k2&& = 7: PUT #2, 1, k2&&: k2&& = 0: PUT #2, 9, k2&&: GET #2, 1, a(f(5)): CALL show("GET #2, 1, a(f(5))")
    CALL fill: k2&& = 7: PUT #2, 1, k2&&: k2&& = 0: PUT #2, 9, k2&&: GET #2, f(1), a(5): CALL show("GET #2, f(1), a(5)")
    CALL fill: k2&& = 7: PUT #2, 1, k2&&: k2&& = 0: PUT #2, 9, k2&&: GET #2, 1, s(f(5)): CALL show("GET #2, 1, s(f(5))")
    CALL fill: k2&& = 7: PUT #2, 1, k2&&: k2&& = 0: PUT #2, 9, k2&&: GET #2, f(1), x(5): CALL show("GET #2, f(1), x(5)")
    CALL fill: k2&& = 7: PUT #2, 1, k2&&: k2&& = 0: PUT #2, 9, k2&&: GET #2, f(1), p(5): CALL show("GET #2, f(1), p(5)")
    CALL fill: PUT #2, f(1), a(5): GET #2, 1, a(2): CALL show("PUT #2, f(1), a(5): GET #2, 1, a(2)")
    CALL fill: PUT #2, f(1), s(5): GET #2, 1, x(2): CALL show("PUT #2, f(1), s(5): GET #2, 1, x(2)")
NEXT
SYSTEM
h: PRINT "error"; ERR; : RESUME NEXT
SUB fill
    REDIM a(300) AS LONG, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t, p(300) AS q
    REDIM i6(300) AS _INTEGER64, si(300) AS SINGLE, d(300) AS DOUBLE, g2(20, 10) AS LONG
    FOR i = 0 TO 300
        a(i) = i
        s(i) = "s" + STR$(i)
        x(i) = "x" + STR$(i)
        r(i).n = i: r(i).s = "r" + STR$(i): r(i).f = "f" + STR$(i): r(i).m(2).k = i * 2: r(i).m(2).s = "m" + STR$(i): r(i).w(3) = -i
        p(i).n = i: p(i).d = i + .25
        i6(i) = i
        si(i) = i + .5
        d(i) = i + .5
    NEXT
    FOR i = 0 TO 20: FOR j = 0 TO 10: g2(i, j) = i * 100 + j: NEXT: NEXT
    cnt = 0
END SUB
SUB resize
    cnt = cnt + 1
    SELECT CASE how
        CASE 1 ' more elements
            REDIM _PRESERVE a(400 + cnt) AS LONG, s(400 + cnt) AS STRING, x(400 + cnt) AS STRING * 5, r(400 + cnt) AS t, p(400 + cnt) AS q
            REDIM _PRESERVE i6(400 + cnt) AS _INTEGER64, si(400 + cnt) AS SINGLE, d(400 + cnt) AS DOUBLE, g2(20, 11 + cnt) AS LONG
        CASE 2 ' fewer
            REDIM _PRESERVE a(100 + cnt) AS LONG, s(100 + cnt) AS STRING, x(100 + cnt) AS STRING * 5, r(100 + cnt) AS t, p(100 + cnt) AS q
            REDIM _PRESERVE i6(100 + cnt) AS _INTEGER64, si(100 + cnt) AS SINGLE, d(100 + cnt) AS DOUBLE, g2(20, 9) AS LONG
        CASE 3 ' new ones
            REDIM a(400 + cnt) AS LONG, s(400 + cnt) AS STRING, x(400 + cnt) AS STRING * 5, r(400 + cnt) AS t, p(400 + cnt) AS q
            REDIM i6(400 + cnt) AS _INTEGER64, si(400 + cnt) AS SINGLE, d(400 + cnt) AS DOUBLE, g2(20, 11 + cnt) AS LONG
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
FUNCTION fq&& (n)
    CALL resize
    fq = n
END FUNCTION
FUNCTION fs! (n)
    CALL resize
    fs = n
END FUNCTION
FUNCTION fd# (n)
    CALL resize
    fd = n
END FUNCTION
SUB five (p$, m)
    PRINT p$; m; " "; : p$ = p$ + "+": m = m + 1
END SUB
SUB show (l$)
    PRINT l$; a(1); a(2); a(5); s(1); ","; s(2); ","; s(5); ","; x(1); ","; x(2); ","; x(5); ","; r(1).n; r(1).s; r(2).n; r(2).s; r(3).s; p(1).n; p(1).d; p(2).n; p(5).n; i6(5); si(5); d(5)
END SUB
DATA 11
