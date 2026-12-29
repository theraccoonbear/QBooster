' An error in the selector of ON ... GOTO and ON ... GOSUB is handled at the label, before the first statement there, with RESUME NEXT; which line and ERL the handler sees
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED e(9) AS LONG, s0(9) AS STRING, k, im, im2, i32
im = _NEWIMAGE(64, 64, 256): im2 = _NEWIMAGE(64, 64, 256): i32 = _NEWIMAGE(9, 9, 32)
ON ERROR GOTO fail
n "PRINT": ON e(99) + 1 GOTO a0
r -1
a0: PRINT " acts";
n "LET": ON e(99) + 1 GOTO a1
r -1
a1: k = 7
r k
n "LET string": ON e(99) + 1 GOTO a2
r -1
a2: q$ = "b"
_DEST _CONSOLE: PRINT " "; q$;
n "SUB": ON e(99) + 1 GOTO a3
r -1
a3: two 3
r k
n "PSET": ON e(99) + 1 GOTO a4
r -1
a4: PSET (5, 5), 3
r POINT(5, 5)
n "PRESET": ON e(99) + 1 GOTO a5
r -1
a5: PRESET (5, 5), 3
r POINT(5, 5)
n "LINE": ON e(99) + 1 GOTO a6
r -1
a6: LINE (4, 5)-(6, 5), 3
r POINT(5, 5)
n "CIRCLE": ON e(99) + 1 GOTO a7
r -1
a7: CIRCLE (5, 5), 0, 3
r POINT(5, 5)
n "PAINT": ON e(99) + 1 GOTO a8
r -1
a8: PAINT (5, 5), 3
r POINT(5, 5)
n "CLS": ON e(99) + 1 GOTO a9
r -1
a9: CLS , 3
r POINT(5, 5)
n "_PRINTSTRING": ON e(99) + 1 GOTO a10
r -1
a10: _PRINTSTRING (0, 0), CHR$(219)
r POINT(5, 5)
n "COLOR": ON e(99) + 1 GOTO a11
r -1
a11: COLOR 3
r _DEFAULTCOLOR
n "LOCATE": ON e(99) + 1 GOTO a12
r -1
a12: LOCATE 2, 3
r CSRLIN * 10 + POS(0)
n "_FONT": ON e(99) + 1 GOTO a13
r -1
a13: _FONT 8
r _FONT
n "PCOPY": ON e(99) + 1 GOTO a14
r -1
a14: PCOPY im, im2
_SOURCE im2: r POINT(1, 1): _SOURCE im
n "_DONTBLEND": ON e(99) + 1 GOTO a15
r -1
a15: _DONTBLEND i32
r _BLEND(i32)
n "_SOURCE": ON e(99) + 1 GOTO a16
r -1
a16: _SOURCE im2
r _SOURCE = im2: _SOURCE im
n "_DEST": ON e(99) + 1 GOTO a17
r -1
a17: _DEST im2
r _DEST = im2: _DEST im
n "MKDIR": ON e(99) + 1 GOTO a18
r -1
a18: MKDIR "on_goto_err_d"
r _DIREXISTS("on_goto_err_d"): RMDIR "on_goto_err_d"
n "OPEN": ON e(99) + 1 GOTO a19
r -1
a19: OPEN "on_goto_err_f" FOR OUTPUT AS #1
CLOSE #1: r _FILEEXISTS("on_goto_err_f"): KILL "on_goto_err_f"
PRINT
PRINT "GOSUB"
n "PRINT": ON e(99) + 1 GOSUB b0
n "LET": ON e(99) + 1 GOSUB b1
r k
n "LET string": ON e(99) + 1 GOSUB b2
_DEST _CONSOLE: PRINT " "; q$;
n "SUB": ON e(99) + 1 GOSUB b3
r k
n "PSET": ON e(99) + 1 GOSUB b4
r POINT(5, 5)
n "PRESET": ON e(99) + 1 GOSUB b5
r POINT(5, 5)
n "LINE": ON e(99) + 1 GOSUB b6
r POINT(5, 5)
n "CIRCLE": ON e(99) + 1 GOSUB b7
r POINT(5, 5)
n "PAINT": ON e(99) + 1 GOSUB b8
r POINT(5, 5)
n "CLS": ON e(99) + 1 GOSUB b9
r POINT(5, 5)
n "_PRINTSTRING": ON e(99) + 1 GOSUB b10
r POINT(5, 5)
n "COLOR": ON e(99) + 1 GOSUB b11
r _DEFAULTCOLOR
n "LOCATE": ON e(99) + 1 GOSUB b12
r CSRLIN * 10 + POS(0)
n "_FONT": ON e(99) + 1 GOSUB b13
r _FONT
n "PCOPY": ON e(99) + 1 GOSUB b14
_SOURCE im2: r POINT(1, 1): _SOURCE im
n "_DONTBLEND": ON e(99) + 1 GOSUB b15
r _BLEND(i32)
n "_SOURCE": ON e(99) + 1 GOSUB b16
r _SOURCE = im2: _SOURCE im
n "_DEST": ON e(99) + 1 GOSUB b17
r _DEST = im2: _DEST im
n "MKDIR": ON e(99) + 1 GOSUB b18
r _DIREXISTS("on_goto_err_d"): RMDIR "on_goto_err_d"
n "OPEN": ON e(99) + 1 GOSUB b19
CLOSE #1: r _FILEEXISTS("on_goto_err_f"): KILL "on_goto_err_f"
PRINT
PRINT "selectors"
n "second": ON e(99) + 2 GOTO c1, c2
c1: r 1
c2: r 2
n "above": ON e(99) + 3 GOTO c3, c3
r 0
c3: r 3
n "negative": ON e(99) - 1 GOTO c4
r 0
c4: r 4
n "FUNCTION": ON bad(1) GOTO c5
r 0
c5: r 5
n "SQR": ON SQR(-1 - e(0)) + 1 GOTO c6
r 0
c6: r 6
n "string": ON ASC(s0(0)) + 1 GOTO c7
r 0
c7: r 7
n "no error": ON e(9) + 1 GOTO c8
r 0
c8: r 8
n "in IF": IF k <> 99 THEN ON e(99) + 1 GOTO c9
r 0
c9: r 9
PRINT
PRINT "places"
10 k = 0
ON e(99) + 1 GOTO 20
r 0
20
r ERL
30 k = k + 1: r k
IF k < 3 THEN ON e(99) + 1 GOTO 30
inSub
SYSTEM
b0: PRINT " acts";
RETURN
b1: k = 7
RETURN
b2: q$ = "b"
RETURN
b3: two 3
RETURN
b4: PSET (5, 5), 3
RETURN
b5: PRESET (5, 5), 3
RETURN
b6: LINE (4, 5)-(6, 5), 3
RETURN
b7: CIRCLE (5, 5), 0, 3
RETURN
b8: PAINT (5, 5), 3
RETURN
b9: CLS , 3
RETURN
b10: _PRINTSTRING (0, 0), CHR$(219)
RETURN
b11: COLOR 3
RETURN
b12: LOCATE 2, 3
RETURN
b13: _FONT 8
RETURN
b14: PCOPY im, im2
RETURN
b15: _DONTBLEND i32
RETURN
b16: _SOURCE im2
RETURN
b17: _DEST im2
RETURN
b18: MKDIR "on_goto_err_d"
RETURN
b19: OPEN "on_goto_err_f" FOR OUTPUT AS #1
RETURN
fail: d = _DEST: _DEST _CONSOLE: PRINT " error"; ERR; "line"; _ERRORLINE; "ERL"; ERL;: _DEST d: RESUME NEXT

SUB n (t$)
    _DEST _CONSOLE: PRINT: PRINT t$; ":";
    _DEST im: _SOURCE im: CLS: COLOR 15: LOCATE 1, 1: _FONT 16: k = 0: q$ = "a": _BLEND i32
    IF t$ = "PCOPY" THEN LINE (0, 0)-(63, 63), 3, BF
    IF t$ = "PRINT" THEN _DEST _CONSOLE
END SUB
SUB r (v)
    d = _DEST: _DEST _CONSOLE: PRINT v;: _DEST d
END SUB
SUB two (v)
    k = 2 * v
END SUB
FUNCTION bad (v)
    bad = v
    ERROR 77
END FUNCTION
SUB inSub
    n "SUB": ON e(99) + 1 GOTO s1
    r 0
    s1: PSET (5, 5), 3
    r POINT(5, 5)
    n "SUB GOSUB": ON e(99) + 1 GOSUB s2
    r POINT(5, 5): EXIT SUB
    s2: PSET (5, 5), 3: RETURN
END SUB
