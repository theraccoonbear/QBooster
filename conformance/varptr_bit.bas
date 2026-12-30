' VARPTR$ of _BIT * n: the type byte (64 + n, 64 for n = 64, 128 more for _UNSIGNED), = of them in PLAY (up to 56 bits, and 64, which reads 0; the _UNSIGNED ones are read as signed, the others as unsigned) and in DRAW (error 5)
$CONSOLE:ONLY
DIM SHARED e AS LONG
DIM b AS _BIT, ub AS _UNSIGNED _BIT, b3 AS _BIT * 3, u3 AS _UNSIGNED _BIT * 3, b7 AS _BIT * 7, u7 AS _UNSIGNED _BIT * 7
DIM b32 AS _BIT * 32, b33 AS _BIT * 33, u33 AS _UNSIGNED _BIT * 33, b56 AS _BIT * 56, u56 AS _UNSIGNED _BIT * 56
DIM b57 AS _BIT * 57, u57 AS _UNSIGNED _BIT * 57, b63 AS _BIT * 63, b64 AS _BIT * 64, u64 AS _UNSIGNED _BIT * 64
DIM img AS LONG
ON ERROR GOTO handler
PRINT ASC(VARPTR$(b)); ASC(VARPTR$(ub)); ASC(VARPTR$(b3)); ASC(VARPTR$(u3)); ASC(VARPTR$(b7)); ASC(VARPTR$(u7))
PRINT ASC(VARPTR$(b32)); ASC(VARPTR$(b33)); ASC(VARPTR$(u33)); ASC(VARPTR$(b56)); ASC(VARPTR$(u56))
PRINT ASC(VARPTR$(b57)); ASC(VARPTR$(u57)); ASC(VARPTR$(b63)); ASC(VARPTR$(b64)); ASC(VARPTR$(u64))
PLAY "MB T255 L64"
b = -1: PLAY "O=" + VARPTR$(b): Show "_BIT -1"
b = 0: PLAY "O=" + VARPTR$(b): Show "_BIT 0"
ub = 1: PLAY "O=" + VARPTR$(ub): Show "_UNSIGNED _BIT 1"
b3 = 3: PLAY "O=" + VARPTR$(b3): Show "_BIT * 3, 3"
b3 = -1: PLAY "O=" + VARPTR$(b3): Show "_BIT * 3, -1"
u3 = 3: PLAY "O=" + VARPTR$(u3): Show "_UNSIGNED _BIT * 3, 3"
u3 = 7: PLAY "O=" + VARPTR$(u3): Show "_UNSIGNED _BIT * 3, 7"
b7 = -1: PLAY "O=" + VARPTR$(b7): Show "_BIT * 7, -1"
u7 = 5: PLAY "O=" + VARPTR$(u7): Show "_UNSIGNED _BIT * 7, 5"
b32 = 6: PLAY "O=" + VARPTR$(b32): Show "_BIT * 32, 6"
b32 = -1: PLAY "T=" + VARPTR$(b32): Show "_BIT * 32, -1"
b33 = 4: PLAY "O=" + VARPTR$(b33): Show "_BIT * 33, 4"
u33 = -1: PLAY "T=" + VARPTR$(u33): Show "_UNSIGNED _BIT * 33, all ones"
b56 = 3: PLAY "O=" + VARPTR$(b56): Show "_BIT * 56, 3"
b56 = -1: PLAY "T=" + VARPTR$(b56): Show "_BIT * 56, -1"
u56 = -1: PLAY "T=" + VARPTR$(u56): Show "_UNSIGNED _BIT * 56, all ones"
b57 = 3: PLAY "O=" + VARPTR$(b57): Show "_BIT * 57"
u57 = 3: PLAY "O=" + VARPTR$(u57): Show "_UNSIGNED _BIT * 57"
b63 = 3: PLAY "O=" + VARPTR$(b63): Show "_BIT * 63"
b64 = 3: PLAY "O=" + VARPTR$(b64): Show "_BIT * 64"
u64 = 3: PLAY "O=" + VARPTR$(u64): Show "_UNSIGNED _BIT * 64"
img = _NEWIMAGE(32, 16, 32)
_DEST img
b7 = 3: DRAW "R=" + VARPTR$(b7)
_DEST _CONSOLE
Show "DRAW, _BIT * 7"
_DEST img
u7 = 3: DRAW "R=" + VARPTR$(u7)
_DEST _CONSOLE
Show "DRAW, _UNSIGNED _BIT * 7"
SYSTEM
handler:
e = ERR
RESUME NEXT
SUB Show (t AS STRING)
    PRINT t; ":"; e
    e = 0
END SUB
