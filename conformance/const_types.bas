' CONST typing: integer constants are _INTEGER64, float constants DOUBLE, suffixes; const of const; consts in FOR bounds, SELECT and SUBs
$CONSOLE:ONLY
CONST a = 0.1, b = 1 / 3, c = a * 3, d = 5 \ 2, e% = 7, f! = 0.1, g# = 0.1, h$ = "str", k = 100000, m = -5, n = &HFF
CONST big = 3000000000, neg = -32768, e2 = 1E+3, p = 7 MOD 3, q = 2 ^ 10, r = NOT 0, w = (k + 1) * 2
CONST lo = 2, hi = lo * 3
DIM s AS SINGLE, l AS LONG, i AS INTEGER
PRINT a; b; c; d; e%; f!; g#; h$; k; m; n
PRINT big; neg; e2; p; q; r; w
PRINT a * 3; b * 3; k * k; f! * 3; e% * 3
s = b: PRINT s
l = b * 10: PRINT l
FOR i = lo TO hi
    PRINT i;
NEXT
PRINT
PRINT LEN(h$); h$ + "!"
ShowConsts
SYSTEM

SUB ShowConsts
    CONST local = 42
    PRINT lo; hi; local; h$
END SUB
