' SWAP of STRING and STRING * n variables in every pairing: a fixed string takes the other value padded or cut, the other side its whole n bytes
$CONSOLE:ONLY
DIM a AS STRING, b AS STRING
a = "first": b = "second value": SWAP a, b: PRINT "["; a; "] ["; b; "]"
a = "": b = "x": SWAP a, b: PRINT "["; a; "] ["; b; "]"; LEN(a); LEN(b)
s$ = "dollar": t$ = "sign": SWAP s$, t$: PRINT s$; " "; t$
DIM f4 AS STRING * 4, f6 AS STRING * 6
' a fresh STRING * n holds NULs
a = "": SWAP a, f4: PRINT LEN(a); ASC(a, 1); ASC(a, 4); "["; f4; "]"
f4 = "abcd": f6 = "uvwxyz": SWAP f4, f6: PRINT "["; f4; "] ["; f6; "]"
f4 = "ab": f6 = "lmnopq": SWAP f6, f4: PRINT "["; f4; "] ["; f6; "]"
f4 = "wxyz": a = "a much longer string": SWAP f4, a: PRINT "["; f4; "] ["; a; "]"
f6 = "123456": a = "1": SWAP a, f6: PRINT "["; f6; "] ["; a; "]"
DIM g4 AS STRING * 4
f4 = "pq": g4 = "rstu": SWAP f4, g4: PRINT "["; f4; "] ["; g4; "]"
' the same variable on both sides
a = "self": SWAP a, a: PRINT a
f4 = "same": SWAP f4, f4: PRINT f4
' strings passed by reference
a = "one": b = "two": SwapStr a, b: PRINT a; " "; b
f4 = "four": a = "x": SwapStr f4, a: PRINT "["; f4; "] ["; a; "]"
' the value of a string SWAP is the variable's own: an earlier copy is untouched
a = "left": b = "right": c$ = a: SWAP a, b: PRINT a; " "; b; " "; c$
SYSTEM

SUB SwapStr (x AS STRING, y AS STRING)
    SWAP x, y
END SUB
