' The order in which qb64pe evaluates the operands of the file, string, memory and sound statements when they read a file (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    w(9) AS LONG
END TYPE
TYPE ts
    n AS LONG
    s AS STRING
END TYPE
TYPE tm
    n AS LONG
    m AS _MEM
END TYPE
ON ERROR GOTO fail
DIM SHARED a(20) AS LONG, b(20) AS LONG, g(9, 9) AS LONG, s(9) AS STRING, x(9) AS STRING * 6, r(9) AS t, mb AS _MEM
DIM w(100) AS _BYTE, by AS _BYTE, ru(9) AS tm, mm(9) AS _MEM
mb = _MEMNEW(64): _MEMFILL mb, mb.OFFSET, 64, 0 AS _BYTE
FOR i = 0 TO 9
    a(i) = 100 + i: b(i) = 200 + i: r(i).n = i: s(i) = "abcdef" + CHR$(48 + i): x(i) = "ABCDE" + CHR$(48 + i): mm(i) = mb
    FOR j = 0 TO 9: g(i, j) = 1000 + 10 * i + j: r(i).w(j) = 2000 + 10 * i + j: NEXT
NEXT
DIM rs(9) AS ts: FOR i = 0 TO 9: rs(i).n = i: rs(i).s = CHR$(65 + i): NEXT
OPEN "stmt_order_d" FOR OUTPUT AS #8: FOR i = 1 TO 9: PRINT #8, "line"; i: NEXT: CLOSE #8: OPEN "stmt_order_d" FOR INPUT AS #8
im = _DEST
nx "456": OPEN "stmt_order_s" + INPUT$(1, #9) FOR RANDOM AS #VAL(INPUT$(1, #9)) LEN = VAL(INPUT$(1, #9)): PUT #5, 3, by: l LOF(5): l _FILEEXISTS("stmt_order_s6")
nx "25": SEEK #VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)): l SEEK(5)
nx "315": LOCK #VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) TO VAL(INPUT$(1, #9)): l 0
nx "315": UNLOCK #VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) TO VAL(INPUT$(1, #9)): l 0
nx "275": PUT #VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)), a(VAL(INPUT$(1, #9))): l LOF(5)
nx "275": GET #VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)), b(VAL(INPUT$(1, #9))): l b(2)
nx "1336": FIELD #5, VAL(INPUT$(1, #9)) AS s(VAL(INPUT$(1, #9))), VAL(INPUT$(1, #9)) AS s(VAL(INPUT$(1, #9))): FOR i = 0 TO 9: l LEN(s(i)): NEXT: CLOSE #5
nx "7241": OPEN MID$("ROIA", VAL(INPUT$(1, #9)), 1), #VAL(INPUT$(1, #9)), "stmt_order_s" + INPUT$(1, #9), VAL(INPUT$(1, #9)): l _FILEEXISTS("stmt_order_s2"): PUT #4, 2, by: l LOF(4): CLOSE #4
nx "z234": MID$(s(VAL(INPUT$(1, #9))), VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))) = INPUT$(1, #9): strs
nx "xy4": LSET s(VAL(INPUT$(1, #9))) = INPUT$(2, #9): strs
nx "xy4": RSET x(VAL(INPUT$(1, #9))) = INPUT$(2, #9): strs
nx "423": ASC(s(VAL(INPUT$(1, #9))), VAL(INPUT$(1, #9))) = VAL(INPUT$(1, #9)) + 48: strs
nx "35": SWAP a(VAL(INPUT$(1, #9))), b(VAL(INPUT$(1, #9))): nums
nx "35": SWAP s(VAL(INPUT$(1, #9))), x(VAL(INPUT$(1, #9))): strs
nx "3542": SWAP r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9))), g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))): nums
DIM er(9) AS t: FOR i = 0 TO 9: er(i).w(1) = i + 1: NEXT
nx "35": ERASE r(VAL(INPUT$(1, #9))).w, er(VAL(INPUT$(1, #9))).w: l r(3).w(1): l r(5).w(1): l er(3).w(1): l er(5).w(1): FOR i = 0 TO 9: r(3).w(i) = 2030 + i: NEXT
nx "82": LINE INPUT #VAL(INPUT$(1, #9)), s(VAL(INPUT$(1, #9))): strs
nx "83": INPUT #VAL(INPUT$(1, #9)), s(VAL(INPUT$(1, #9))): strs
nx "523": g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))) = VAL(INPUT$(1, #9)): nums
nx "523": r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9))) = VAL(INPUT$(1, #9)): nums
nx "5231": g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))) = r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9))): nums
nx "35": r(VAL(INPUT$(1, #9))) = r(VAL(INPUT$(1, #9))): nums
nx "35": s(VAL(INPUT$(1, #9))) = s(VAL(INPUT$(1, #9))): strs
nx "3535": rs(VAL(INPUT$(1, #9))) = rs(VAL(INPUT$(1, #9))): FOR i = 0 TO 9: PRINT rs(i).n; rs(i).s;: NEXT
nx "3546": rs(VAL(INPUT$(1, #9))) = rs(VAL(INPUT$(1, #9))): FOR i = 0 TO 9: PRINT rs(i).n; rs(i).s;: NEXT
nx "35": ru(VAL(INPUT$(1, #9))).m = mm(VAL(INPUT$(1, #9))): FOR i = 0 TO 9: l ru(i).m.SIZE: NEXT
nx "35": mm(VAL(INPUT$(1, #9))) = mm(VAL(INPUT$(1, #9))): FOR i = 0 TO 9: l mm(i).SIZE: mm(i) = mb: NEXT
nx "35354": mm(VAL(INPUT$(1, #9))) = _MEM(g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))): FOR i = 0 TO 9: l mm(i).SIZE: mm(i) = mb: NEXT
nx "35": _MEMPUT mb, mb.OFFSET + VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) AS _BYTE: bytes
nx "35555552": _MEMPUT mm(VAL(INPUT$(1, #9))), mb.OFFSET + VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) AS _BYTE: bytes
nx "35": _MEMPUT mb, mb.OFFSET + VAL(INPUT$(1, #9)), a(VAL(INPUT$(1, #9))): bytes
nx "35555552": _MEMGET mm(VAL(INPUT$(1, #9))), mb.OFFSET + VAL(INPUT$(1, #9)), a(VAL(INPUT$(1, #9))): nums
nx "35555552": l _MEMGET(mm(VAL(INPUT$(1, #9))), mb.OFFSET + VAL(INPUT$(1, #9)), _BYTE): l 0
nx "3524": _MEMFILL mm(VAL(INPUT$(1, #9))), mb.OFFSET + VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) AS _BYTE: bytes
nx "352": _MEMFILL mb, mb.OFFSET + VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)), a(VAL(INPUT$(1, #9))): bytes
nx "35214": _MEMCOPY mm(VAL(INPUT$(1, #9))), mb.OFFSET + VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) TO mm(VAL(INPUT$(1, #9))), mb.OFFSET + VAL(INPUT$(1, #9)): bytes
nx "35214": READ g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), a(VAL(INPUT$(1, #9))): nums
nx "2938": REDIM q(VAL(INPUT$(1, #9)) TO VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) + 3 TO VAL(INPUT$(1, #9)) + 9): l LBOUND(q): l UBOUND(q): l LBOUND(q, 2): l UBOUND(q, 2)
nx "293": FOR i = VAL(INPUT$(1, #9)) TO VAL(INPUT$(1, #9)) STEP VAL(INPUT$(1, #9)): NEXT: l i
nx "001200": SOUND VAL(INPUT$(3, #9)), VAL(INPUT$(3, #9)): l 1
nx "1524509": SOUND VAL(INPUT$(1, #9)) * 100, VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) / 9, VAL(INPUT$(1, #9)) / 9, VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)) / 9, VAL(INPUT$(1, #9)): l 7
nx "T99cc": PLAY INPUT$(1, #9), INPUT$(4, #9): l 2
nx "52": _WAVE VAL(INPUT$(1, #9)), w(), VAL(INPUT$(1, #9)): l 3
nx "35": l r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9)))
nx "35": l g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))
nx "35": l _OFFSET(r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9)))) - _OFFSET(r(0))
nx "35": l _OFFSET(g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9)))) - _OFFSET(g(0, 0))
nx "7835": two r(VAL(INPUT$(1, #9))).w(VAL(INPUT$(1, #9))), g(VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))): nums
CLOSE
SYSTEM
DATA 1,2,3,4,5
fail:
_DEST _CONSOLE: PRINT " error"; ERR;: _DEST im: RESUME NEXT
SUB nx (d$)
    d = _DEST: _DEST _CONSOLE: PRINT: PRINT d$; ":";: _DEST d
    CLOSE #9
    OPEN "stmt_order_n" FOR OUTPUT AS #9: PRINT #9, d$;: CLOSE #9
    OPEN "stmt_order_n" FOR INPUT AS #9
END SUB
SUB l (n)
    d = _DEST: _DEST _CONSOLE: PRINT n;: _DEST d
END SUB
SUB two (x, y)
    x = x + 100: y = y + 1000
END SUB
SUB nums
    h = 0
    FOR i = 0 TO 9
        IF a(i) <> 100 + i THEN PRINT " a"; i; a(i);
        IF b(i) <> 200 + i THEN PRINT " b"; i; b(i);
        a(i) = 100 + i: b(i) = 200 + i
        IF r(i).n <> i THEN PRINT " n"; i; r(i).n;
        r(i).n = i
        FOR j = 0 TO 9
            IF g(i, j) <> 1000 + 10 * i + j THEN PRINT " g"; i; j; g(i, j);
            IF r(i).w(j) <> 2000 + 10 * i + j THEN PRINT " w"; i; j; r(i).w(j);
            g(i, j) = 1000 + 10 * i + j: r(i).w(j) = 2000 + 10 * i + j
        NEXT
    NEXT
END SUB
SUB strs
    FOR i = 0 TO 9
        IF s(i) <> "abcdef" + CHR$(48 + i) THEN PRINT " s"; i; s(i);
        IF x(i) <> "ABCDE" + CHR$(48 + i) THEN PRINT " x"; i; x(i);
        s(i) = "abcdef" + CHR$(48 + i): x(i) = "ABCDE" + CHR$(48 + i)
    NEXT
END SUB
SUB bytes
    DIM v AS _BYTE
    FOR i = 0 TO 31
        _MEMGET mb, mb.OFFSET + i, v
        PRINT v;
        _MEMPUT mb, mb.OFFSET + i, i AS _BYTE
    NEXT
END SUB
