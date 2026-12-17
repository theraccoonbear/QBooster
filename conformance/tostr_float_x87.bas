' _TOSTR$ of _FLOAT values (%.19LG with F for the exponent): variables, integer divisions, digits -1 to 21; the digits come from the 64-bit x87 mantissa
' requires: x87-long-double
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM f AS _FLOAT, k AS LONG
f = 1: f = f / 3
PRINT "["; _TOSTR$(f); "]["; _TOSTR$(1 / 3); "]["; _TOSTR$(2 / 3); "]["; _TOSTR$(10 / 4); "]"
f = 1D+30
PRINT "["; _TOSTR$(0##); "]["; _TOSTR$(-0.5##); "]["; _TOSTR$(f); "]["; _TOSTR$(1 / f); "]"
PRINT "["; _TOSTR$(_ATAN2(1, 1)); "]["; _TOSTR$(EXP(1&)); "]["; _TOSTR$(SQR(2&&)); "]"
PRINT "["; _TOSTR$(12345678901234567890##); "]["; _TOSTR$(1234567890123456789##); "]"
f = 1D+308: f = f * f
PRINT "["; _TOSTR$(f); "]"
FOR k = 1 TO 5: f = f * f: NEXT
PRINT "["; _TOSTR$(f); "]["; _TOSTR$(-f); "]"
f = 1: f = f / 7
FOR k = -1 TO 21
    PRINT k; "["; _TOSTR$(f, k); "]["; _TOSTR$(f * 1D+100, k); "]"
NEXT
SYSTEM
bad:
PRINT "(error"; ERR; ")";
RESUME NEXT
