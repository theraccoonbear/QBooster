' The order in which qb64pe evaluates the operands of the file and sound statements, of PRINT USING, FOR and REDIM (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED lg$
ON ERROR GOTO fail
DIM w(100) AS _BYTE, a(20) AS LONG
im = _NEWIMAGE(16, 16, 32): _DEST im
OPEN s$(1, "stmt_order_a.tmp") FOR RANDOM AS #t(5) LEN = t(6): l "open"
SEEK #t(5), t(2): l "seek"
LOCK #t(5), t(1) TO t(3): l "lock"
UNLOCK #t(5), t(1) TO t(3): l "unlock"
LOCK #t(5), t(2): l "lock1"
UNLOCK #t(5), t(2): l "unlock1"
OPEN s$(1, "stmt_order_b.tmp") FOR OUTPUT AS #t(4): l "opena"
WRITE #t(4), t(2), s$(3, "x"): l "write"
WIDTH #t(4), t(80): l "widthf"
PRINT #t(4), t(2); s$(3, "x"); TAB(t(20)); t(5): l "print"
PRINT #t(4), USING s$(1, "## &"); t(2); s$(3, "x"): l "printu"
PRINT USING s$(1, "## &"); t(2); s$(3, "x"): l "printus"
CLOSE #t(4), #t(5): l "close"
OPEN s$(1, "R"), #t(3), s$(2, "stmt_order_a.tmp"), t(8): l "opengw"
CLOSE t(3): l "close1"
OPEN s$(1, "O"), t(3), s$(2, "stmt_order_b.tmp"): l "opengw3"
CLOSE: l "close2"
NAME s$(1, "stmt_order_b.tmp") AS s$(2, "stmt_order_c.tmp"): l "name"
KILL s$(1, "stmt_order_a.tmp"): KILL s$(2, "stmt_order_c.tmp"): l "kill"
SOUND t(100), t(0): l "sound"
SOUND t(100), t(0), t(1), t(-1), t(2), t(3), t(4): l "sound7"
SOUND t(100), t(0), , , t(2): l "sound5"
PLAY s$(1, "L64"), s$(2, "L64"), s$(3, "L64"), s$(4, "L64"): l "play"
PLAY s$(1, "L64"), , s$(3, "L64"): l "play2"
_SNDRAW t(0), t(1): l "sndraw"
_WAVE t(1), w(), t(2): l "wave"
_ICON im + 0 * t(1), im + 0 * t(2): l "icon"
_SCREENMOVE t(1), t(2): l "screenmove"
REDIM q(t(1) TO t(2), t(3) TO t(4)): l "redim"
REDIM _PRESERVE q(t(1) TO t(2), t(3) TO t(5)): l "redimp"
REDIM q(t(1), t(2)), q2(t(3)): l "redim2"
FOR i = t(1) TO t(3) STEP t(2): NEXT: l "for"
SYSTEM
fail:
_DEST _CONSOLE: PRINT "error"; ERR;: _DEST im: RESUME NEXT
SUB l (n$)
    SHARED im AS LONG
    _DEST _CONSOLE: PRINT n$; ":"; lg$: _DEST im
    lg$ = ""
END SUB
FUNCTION t (n)
    lg$ = lg$ + STR$(n)
    t = n
END FUNCTION
FUNCTION s$ (n, a$)
    lg$ = lg$ + STR$(n)
    s$ = a$
END FUNCTION
