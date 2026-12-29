' Which file, string and memory statements act when one of their operands has raised an error (a subscript out of range)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED e(9) AS LONG, s0(9) AS STRING
DIM a(9) AS LONG, x AS STRING * 6, m AS _MEM, m2 AS _MEM, v AS _BYTE, mm(3) AS _MEM
TYPE tw
    w(3) AS LONG
END TYPE
DIM ta(2) AS tw: ta(0).w(1) = 6
ON ERROR GOTO fail
m = _MEMNEW(16): m2 = _MEMNEW(16): _MEMFILL m, m.OFFSET, 16, 1 AS _BYTE: _MEMFILL m2, m2.OFFSET, 16, 2 AS _BYTE
n "MID$": q$ = "abcdef": MID$(q$, e(99) + 2) = "X": ts q$
n "MID$ value": q$ = "abcdef": MID$(q$, 2) = "X" + s0(99): ts q$
n "LSET": x = "abcdef": LSET x = CHR$(65 + e(99)): ts x
n "RSET": x = "abcdef": RSET x = CHR$(65 + e(99)): ts x
n "ASC": q$ = "abcdef": ASC(q$, e(99) + 2) = 88: ts q$
n "SWAP": a(1) = 1: a(0) = 5: SWAP a(e(99) + 1), a(0): r a(1)
n "LET": k = 1: k = 7 + e(99): r k
n "LET string": q$ = "a": q$ = "b" + s0(99): ts q$
n "LET element": a(1) = 1: a(1) = 7 + e(99): r a(1)
n "_MEMPUT": _MEMPUT m, m.OFFSET + e(99), 7 AS _BYTE: r _MEMGET(m, m.OFFSET, _BYTE)
n "_MEMPUT value": _MEMPUT m, m.OFFSET, 6 + e(99) AS _BYTE: r _MEMGET(m, m.OFFSET, _BYTE)
n "_MEMGET": v = 1: _MEMGET m2, m2.OFFSET + e(99), v: r v
n "_MEMFILL": _MEMFILL m, m.OFFSET + e(99), 1, 8 AS _BYTE: r _MEMGET(m, m.OFFSET, _BYTE)
n "_MEMCOPY": _MEMCOPY m2, m2.OFFSET + e(99), 1 TO m, m.OFFSET: r _MEMGET(m, m.OFFSET, _BYTE)
mm(1) = _MEMNEW(4)
n "_MEMFREE": _MEMFREE mm(e(99) + 1): r _MEMEXISTS(mm(1))
n "OPEN": OPEN "error_skips_1" FOR OUTPUT AS #e(99) + 1: r _FILEEXISTS("error_skips_1"): CLOSE
OPEN "error_skips_2" FOR RANDOM AS #1 LEN = 4: k = 5: PUT #1, 3, k
n "PUT": k = 6: PUT #1, e(99) + 5, k: r LOF(1)
n "PUT value": PUT #1, 6, e(99): r LOF(1)
n "GET": k = 0: GET #1, e(99) + 3, k: r k
n "SEEK": SEEK #1, e(99) + 2: r SEEK(1)
n "FIELD": FIELD #1, e(99) + 2 AS f$: r LEN(f$)
n "CLOSE": CLOSE #e(99) + 1: r LOF(1)
CLOSE: OPEN "error_skips_3" FOR OUTPUT AS #1
n "PRINT #": PRINT #1, "a"; e(99): r LOF(1)
n "PRINT # number": PRINT #e(99) + 1, "a": r LOF(1)
n "WRITE #": WRITE #1, 1, e(99), 2: r LOF(1)
n "PRINT USING": PRINT #1, USING "##"; e(99): r LOF(1)
CLOSE: OPEN "error_skips_4" FOR OUTPUT AS #1: PRINT #1, "11": PRINT #1, "22": CLOSE: OPEN "error_skips_4" FOR INPUT AS #1
n "INPUT #": k = 0: INPUT #e(99) + 1, k: r k
n "INPUT # target": a(1) = 0: INPUT #1, a(e(99) + 1): r a(1)
n "LINE INPUT #": q$ = "z": LINE INPUT #e(99) + 1, q$: ts q$
CLOSE
n "WRITE": WRITE 1, e(99), 2
n "_ECHO": _ECHO "x" + s0(99)
n "FILES": FILES "error_skips_4" + s0(99)
n "KILL": KILL "error_skips_4" + s0(99): r _FILEEXISTS("error_skips_4")
n "NAME": NAME "error_skips_4" AS "error_skips_5" + s0(99): r _FILEEXISTS("error_skips_5")
n "MKDIR": MKDIR "error_skips_d" + s0(99): r _DIREXISTS("error_skips_d")
MKDIR "error_skips_d": c$ = _CWD$
n "CHDIR": CHDIR "error_skips_d" + s0(99): r (_CWD$ = c$)
n "RMDIR": RMDIR "error_skips_d" + s0(99): r _DIREXISTS("error_skips_d")
n "_WRITEFILE": _WRITEFILE "error_skips_6", "x" + s0(99): r _FILEEXISTS("error_skips_6")
n "RANDOMIZE": RANDOMIZE USING 5: q! = RND: RANDOMIZE USING 9: RANDOMIZE USING 5 + e(99): r (RND = q!)
n "READ": READ a(e(99) + 2): r a(2): READ k: r k
n "ENVIRON": ENVIRON "ERROR_SKIPS=" + s0(99) + "y": ts ENVIRON$("ERROR_SKIPS")
n "_CLIPBOARD$": _CLIPBOARD$ = "p": _CLIPBOARD$ = "q" + s0(99): ts _CLIPBOARD$
n "_TITLE": _TITLE "q" + s0(99): ts _TITLE$
n "REDIM": REDIM z(3): REDIM z(e(99) + 5): r UBOUND(z)
n "ERROR": ERROR e(99) + 7
n "ERASE": ERASE ta(e(99)).w: r ta(0).w(1)
n "DIM": DIM y(e(99) + 5): r UBOUND(y)
n "IF": IF e(99) = 0 THEN r 1 ELSE r 2
n "SELECT CASE": SELECT CASE e(99): CASE 0: r 1: CASE ELSE: r 2: END SELECT
n "FOR": FOR i = e(99) TO 1: r i: NEXT
n "_DELAY": t# = TIMER(.001): _DELAY e(99) + 9: r (TIMER(.001) - t# > 8)
n "SLEEP": t# = TIMER(.001): SLEEP e(99) + 9: r (TIMER(.001) - t# > 8)
n "_LIMIT": _LIMIT 100: t# = TIMER(.001): _LIMIT e(99) + .11: r (TIMER(.001) - t# > 8)
n "SUB": two e(99), 5
DATA 5,6
SYSTEM
fail:
d = _DEST: _DEST _CONSOLE: PRINT " error"; ERR;: _DEST d: RESUME NEXT
SUB n (q$)
    d = _DEST: _DEST _CONSOLE: PRINT: PRINT q$; ":";: _DEST d
END SUB
SUB r (y)
    d = _DEST: _DEST _CONSOLE: PRINT y;: _DEST d
END SUB
SUB ts (y$)
    d = _DEST: _DEST _CONSOLE: PRINT " ["; y$; "]";: _DEST d
END SUB
SUB two (p, q)
    r p + q
END SUB
