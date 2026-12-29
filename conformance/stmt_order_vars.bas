' A variable that is an operand of a statement next to a FUNCTION that changes it (docs/adr/1129-operand-evaluation-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED vx, im
DIM a(20) AS LONG
im = _NEWIMAGE(32, 32, 32): it = _NEWIMAGE(80, 25, 0)
_DEST im: _SOURCE im
vx = 1: PSET (vx, b(3)), _RGB32(vx * 50, 1, 1): v "pset"
vx = 1: PSET (b(3), vx), _RGB32(vx * 50, 1, 1): v "pset2"
vx = 1: LINE (vx, b(2))-(vx + 9, b(2)), _RGB32(vx * 50, 1, 1): v "line"
vx = 1: _PRINTSTRING (vx, b(2)), STR$(vx): v "printstring"
_DEST it: vx = 1: LOCATE b(3), vx: lg$ = STR$(CSRLIN) + STR$(POS(0)): _DEST _CONSOLE: PRINT "locate"; lg$
_DEST it: vx = 1: LOCATE vx, b(3): lg$ = STR$(CSRLIN) + STR$(POS(0)): _DEST _CONSOLE: PRINT "locate"; lg$
_DEST it: vx = 1: COLOR vx, b(3): lg$ = STR$(_DEFAULTCOLOR) + STR$(_BACKGROUNDCOLOR): _DEST _CONSOLE: PRINT "color"; lg$
z$ = "abcdefgh": vx = 1: MID$(z$, vx, b(2)) = "QRSTU": PRINT z$
z$ = "abcdefgh": vx = 1: MID$(z$, b(2), vx) = "QRSTU": PRINT z$
OPEN "stmt_order_v.tmp" FOR BINARY AS #4: vx = 1: SEEK #b(3), vx: PRINT SEEK(4)
vx = 1: PUT #b(3), vx * 2, a(vx): PRINT LOF(4): CLOSE #4
vx = 4: OPEN "stmt_order_w.tmp" FOR RANDOM AS #vx LEN = b(1): PUT #5, 3, vx: PRINT LOF(5): CLOSE
OPEN "stmt_order_n" FOR OUTPUT AS #9: PRINT #9, "357924": CLOSE #9: OPEN "stmt_order_n" FOR INPUT AS #9: _DEST im
vx = 1: PSET (VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))), _RGB32(b(5) * 9, 1, 1): v "both"
vx = 1: PSET (VAL(INPUT$(1, #9)), b(3)), _RGB32(VAL(INPUT$(1, #9)) * 9, 1, 1): v "both2"
_DEST _CONSOLE: z$ = "abcdefgh": vx = 1: MID$(z$, VAL(INPUT$(1, #9)), VAL(INPUT$(1, #9))) = STRING$(b(4), "Q"): PRINT z$
SYSTEM
SUB v (n$)
    _DEST _CONSOLE: PRINT n$;
    FOR y = 0 TO 31: FOR x = 0 TO 31
            c = POINT(x, y): IF c <> 0 AND k < 6 THEN PRINT x; y; _RED32(c);: k = k + 1
    NEXT: NEXT
    PRINT: _DEST im: CLS , 0
END SUB
FUNCTION b (n)
    vx = vx + n
    b = vx
END FUNCTION
