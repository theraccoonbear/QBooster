' An operand that raises an error next to one that reads a file: the first one evaluated decides (docs/adr/1825-operands-of-statements-in-order.md)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE tt
    n AS LONG
    w(3) AS LONG
END TYPE
ON ERROR GOTO fail
DIM h AS DOUBLE, hs AS SINGLE, big AS DOUBLE, rr AS tt, r2(3) AS tt, a(9) AS LONG, g(9, 9) AS LONG, b(9) AS LONG
DIM SHARED s AS STRING
s = "abcdefgh": e$ = "": h = .5: hs = .5: z = 0: k = 99: big = 1E+18
con = _DEST: im = _NEWIMAGE(320, 200, 256)
' each line says which character is the next: 1 when the error came first, 2 when INPUT$ did
nx "pow": LOCATE VAL(INPUT$(1, #9)), 5 + (z - 8) ^ h: l
nx "pow single": LOCATE VAL(INPUT$(1, #9)), 5 + (z - 8) ^ hs: l
nx "member": LOCATE VAL(INPUT$(1, #9)), rr.w(k) + 1: l
nx "member of element": LOCATE VAL(INPUT$(1, #9)), r2(1).w(k) + 1: l
nx "element's member": LOCATE VAL(INPUT$(1, #9)), r2(k).w(1) + 1: l
nx "element": LOCATE VAL(INPUT$(1, #9)), a(k) + 1: l
nx "SQR": LOCATE VAL(INPUT$(1, #9)), 5 + SQR(z - 8): l
nx "LOG": LOCATE VAL(INPUT$(1, #9)), 5 + LOG(z): l
nx "EXP": LOCATE VAL(INPUT$(1, #9)), 5 + EXP(k * 9): l
nx "CINT": LOCATE VAL(INPUT$(1, #9)), CINT(big): l
nx "CLNG": LOCATE VAL(INPUT$(1, #9)), CLNG(big): l
nx "ASC": LOCATE VAL(INPUT$(1, #9)), ASC(e$): l
nx "CHR$": LOCATE VAL(INPUT$(1, #9)), LEN(CHR$(z - 1)): l
nx "MID$ pow": MID$(s, VAL(INPUT$(1, #9)), (z - 8) ^ h) = "x": l
nx "MID$ member": MID$(s, VAL(INPUT$(1, #9)), rr.w(k)) = "x": l
nx "MID$ value": MID$(s, VAL(INPUT$(1, #9))) = CHR$(65 + rr.w(k)): l
nx "MID$ target": MID$(s, (z - 8) ^ h) = INPUT$(1, #9): l
nx "SEEK pow": SEEK #VAL(INPUT$(1, #9)) + 7, (z - 8) ^ h: l
nx "SEEK member": SEEK #VAL(INPUT$(1, #9)) + 7, rr.w(k): l
_DEST im
nx "PSET pow": PSET (VAL(INPUT$(1, #9)), (z - 8) ^ h), 3: l
nx "PSET member": PSET (VAL(INPUT$(1, #9)), rr.w(k)), 3: l
nx "PSET pow whole": PSET (VAL(INPUT$(1, #9)), (z - 1) ^ 2), 3: l
nx "PSET SPACE$": PSET (VAL(INPUT$(1, #9)), LEN(SPACE$(z - 1))), 3: l
nx "PSET MID$": PSET (VAL(INPUT$(1, #9)), LEN(MID$(s, z - 1, 2))), 3: l
nx "PSET conversion": PSET (VAL(INPUT$(1, #9)), big), 3: l
nx "PSET colour": PSET (1, VAL(INPUT$(1, #9))), rr.w(k): l
nx "CIRCLE": CIRCLE (VAL(INPUT$(1, #9)), 50), (z - 8) ^ h: l
_DEST con
nx "subscripts pow": g(VAL(INPUT$(1, #9)), (z - 8) ^ h) = 1: l
nx "subscripts member": g(VAL(INPUT$(1, #9)), rr.w(k)) = 1: l
nx "SWAP pow": SWAP a((z - 8) ^ h), b(VAL(INPUT$(1, #9))): l
nx "SWAP member": SWAP a(rr.w(k)), b(VAL(INPUT$(1, #9))): l
CLOSE #9: KILL "stmt_order_e"
SYSTEM
fail:
d = _DEST: _DEST _CONSOLE: PRINT " error"; ERR;: _DEST d: RESUME NEXT
SUB nx (n$)
    d = _DEST: _DEST _CONSOLE: PRINT n$; ":";: _DEST d
    CLOSE #9
    OPEN "stmt_order_e" FOR OUTPUT AS #9: PRINT #9, "12345";: CLOSE #9
    OPEN "stmt_order_e" FOR INPUT AS #9
END SUB
SUB l
    d = _DEST: _DEST _CONSOLE: PRINT " next "; INPUT$(1, #9): _DEST d
    s = "abcdefgh"
END SUB
