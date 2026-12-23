' Probes _BIT values passed to functions and statements: STR$, HEX$, OCT$, ABS, CINT, CLNG, CSNG, SQR, SELECT CASE, MKL$, _SHL, _SHR
$CONSOLE:ONLY
DIM b AS _BIT, ub AS _UNSIGNED _BIT, b3 AS _BIT * 3, b16 AS _BIT * 16, b17 AS _BIT * 17, b32 AS _BIT * 32
b = -1: ub = 1: b3 = -3: b32 = 16777217
PRINT STR$(b); STR$(ub); STR$(b3)
PRINT HEX$(b); " "; HEX$(ub); " "; HEX$(b3); " "; HEX$(b32); " "; OCT$(b3); " "; OCT$(b)
PRINT ABS(b); ABS(b3); ABS(ub)
PRINT CINT(b3); CLNG(b); CSNG(b3)
b16 = 3: b17 = 3: PRINT SQR(b16); SQR(b17); SQR(b32)
SELECT CASE b
    CASE -1: PRINT "minus one"
    CASE ELSE: PRINT "else"
END SELECT
SELECT CASE b3
    CASE 1 TO 3: PRINT "small"
    CASE IS < 0: PRINT "negative"
END SELECT
b3 = 4
PRINT _SHL(b3, 1), _SHR(ub, 1)
PRINT MKL$(b3) = MKL$(-4)
PRINT USING "###"; b3
SYSTEM
