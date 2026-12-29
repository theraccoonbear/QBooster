' Several INPUT$(n) from the keyboard in one statement: the order in which its operands take the keys, in MID$, LSET, RSET, LOCATE, COLOR and SWAP; input typed into the window (docs/adr/1129-operand-evaluation-order.md)
' window
$CONSOLE
'> wait ready
'> tap x
'> tap y
'> tap 2
'> tap 3
'> tap 4
'> tap p
'> tap q
'> tap 5
'> tap r
'> tap t
'> tap 6
'> tap 7
'> tap 8
'> tap 1
'> tap 4
'> tap 2
'> tap 5
DIM s(9) AS STRING, f(9) AS STRING * 6, a(9) AS LONG, b(9) AS LONG, i AS LONG
FOR i = 0 TO 9: s(i) = "abcdef": f(i) = "ABCDEF": a(i) = i: b(i) = 10 + i: NEXT
SCREEN 0
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
MID$(s(VAL(INPUT$(1))), VAL(INPUT$(1)), VAL(INPUT$(1))) = INPUT$(2)
LSET s(VAL(INPUT$(1))) = INPUT$(2)
RSET f(VAL(INPUT$(1))) = INPUT$(2)
LOCATE VAL(INPUT$(1)), VAL(INPUT$(1)): r = CSRLIN: c = POS(0)
COLOR VAL(INPUT$(1)), VAL(INPUT$(1)): fg = _DEFAULTCOLOR: bg = _BACKGROUNDCOLOR
SWAP a(VAL(INPUT$(1))), b(VAL(INPUT$(1)))
_DEST _CONSOLE
FOR i = 0 TO 9: PRINT i; s(i); " "; f(i); a(i); b(i): NEXT
PRINT r; c; fg; bg
SYSTEM
