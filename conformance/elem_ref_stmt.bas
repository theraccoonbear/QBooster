' Statements that take the address of an array element, with a FUNCTION that resizes the array in a subscript or another operand (docs/adr/1822-element-address-last.md)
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
TYPE e
    n AS LONG
    w(3) AS LONG
END TYPE
REDIM SHARED a(0) AS LONG, b(0) AS _BIT * 5, s(0) AS STRING, r(0) AS t, e8(0) AS e
DIM SHARED cnt, how
DIM mm AS _MEM, mb AS _MEM: mb = _MEMNEW(32)
OPEN "elem_ref_stmt.txt" FOR OUTPUT AS #1
FOR i = 1 TO 9: PRINT #1, "21,22": PRINT #1, "line": NEXT
CLOSE #1
OPEN "elem_ref_stmt.txt" FOR INPUT AS #1: OPEN "elem_ref_stmt.out" FOR OUTPUT AS #3
FOR how = 1 TO 3
    PRINT "how"; how
    CALL fill: RESTORE: READ a(f(5)): CALL show("RESTORE: READ a(f(5))")
    CALL fill: RESTORE: READ b(f(5)): CALL show("RESTORE: READ b(f(5))")
    CALL fill: RESTORE: READ r(f(3)).n: CALL show("RESTORE: READ r(f(3)).n")
    CALL fill: INPUT #1, a(1), a(f(5)): CALL show("INPUT #1, a(1), a(f(5))")
    CALL fill: LINE INPUT #f(1), s(5): CALL show("LINE INPUT #f(1), s(5)")
    CALL fill: PRINT #3, s(1); g$(2); s(5): CALL show("PRINT #3, s(1); g$(2); s(5)")
    CALL fill: WRITE s(1), f(2), s(5): CALL show("WRITE s(1), f(2), s(5)")
    CALL fill: mm = _MEM(e8(f(2)).n): PRINT _MEMGET(mm, mm.OFFSET, LONG);: CALL show("mm = _MEM(e8(f(2)).n): PRINT _MEMGET(mm, mm.OFFSET, LONG);")
    CALL fill: mm = _MEM(e8(f(2)).w): PRINT _MEMGET(mm, mm.OFFSET + 8, LONG);: CALL show("mm = _MEM(e8(f(2)).w): PRINT _MEMGET(mm, mm.OFFSET + 8, LONG);")
    CALL fill: _MEMPUT mb, mb.OFFSET, 99 AS LONG: _MEMGET mb, mb.OFFSET + f(0), a(5): CALL show("_MEMPUT mb, mb.OFFSET, 99 AS LONG: _MEMGET mb, mb.OFFSET + f(0), a(5)")
    CALL fill: _MEMPUT mb, mb.OFFSET + f(0), a(5): PRINT _MEMGET(mb, mb.OFFSET, LONG);: CALL show("_MEMPUT mb, mb.OFFSET + f(0), a(5): PRINT _MEMGET(mb, mb.OFFSET, LONG);")
    CALL fill: _MEMPUT mb, mb.OFFSET, e8(f(2)).w: PRINT _MEMGET(mb, mb.OFFSET + 8, LONG);: CALL show("_MEMPUT mb, mb.OFFSET, e8(f(2)).w: PRINT _MEMGET(mb, mb.OFFSET + 8, LONG);")
NEXT
SYSTEM
SUB fill
    REDIM a(300) AS LONG, b(300) AS _BIT * 5, s(300) AS STRING, r(300) AS t, e8(300) AS e
    FOR i = 0 TO 300
        a(i) = i
        b(i) = i MOD 16
        s(i) = "s" + STR$(i)
        r(i).n = i: r(i).s = "r" + STR$(i): r(i).f = "f" + STR$(i): r(i).m(2).k = i * 2: r(i).m(2).s = "m" + STR$(i): r(i).w(3) = -i
        e8(i).n = i: e8(i).w(2) = 2 * i
    NEXT
    cnt = 0
END SUB
SUB resize
    cnt = cnt + 1
    SELECT CASE how
        CASE 1 ' more elements
            REDIM _PRESERVE a(400 + cnt) AS LONG, b(400 + cnt) AS _BIT * 5, s(400 + cnt) AS STRING, r(400 + cnt) AS t, e8(400 + cnt) AS e
        CASE 2 ' fewer
            REDIM _PRESERVE a(100 + cnt) AS LONG, b(100 + cnt) AS _BIT * 5, s(100 + cnt) AS STRING, r(100 + cnt) AS t, e8(100 + cnt) AS e
        CASE 3 ' new ones
            REDIM a(400 + cnt) AS LONG, b(400 + cnt) AS _BIT * 5, s(400 + cnt) AS STRING, r(400 + cnt) AS t, e8(400 + cnt) AS e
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
    PRINT l$; cnt; a(1); a(5); b(5); s(1); ","; s(5); ","; r(3).n; e8(2).n
END SUB
DATA 11
