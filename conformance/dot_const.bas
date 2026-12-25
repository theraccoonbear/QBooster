' Dotted CONST names: numeric and string constants, with a suffix, in an array bound, a constant expression and a SUB's own scope
$CONSOLE:ONLY
CONST idesystem2.w = 7
CONST C.IFLOC = 3
CONST sc.s$ = "txt"
CONST sc.n% = 40
CONST big.v& = idesystem2.w * 100 + C.IFLOC
CONST a.b.c = 2.5
PRINT idesystem2.w; C.IFLOC; sc.s$; sc.n%; big.v&; a.b.c
DIM arr(idesystem2.w) AS LONG
arr(idesystem2.w) = 1234
PRINT UBOUND(arr); arr(7)
PRINT idesystem2.w + C.IFLOC; sc.s$ + "!"
Local
SYSTEM

SUB Local
    CONST loc.k = 11
    PRINT loc.k; idesystem2.w
END SUB
