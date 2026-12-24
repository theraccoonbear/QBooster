' _DEFINE ... AS STRING * n: implicit and DIM'ed arrays, DIM, STATIC, SHARED and REDIM without AS, beside arrays of the same names with $
$CONSOLE:ONLY
_DEFINE A, B AS STRING * 3
a(1) = "abcdef"
PRINT "["; a(1); "]"; LEN(a(1))
a$(1) = "dollar array"
PRINT "["; a$(1); "]"; LEN(a$(1)); "["; a(1); "]"
REDIM b(2)
b(0) = "xy"
b(2) = "123456"
PRINT "["; b(0); "]["; b(1); "]["; b(2); "]"; LEN(b(1))
PRINT LBOUND(b); UBOUND(b)
bs = "scalar"
PRINT "["; bs; "]"; LEN(bs)
DIM bb
bb = "bbbbb"
PRINT "["; bb; "]"; LEN(bb)
DIM SHARED bsh
bsh = "shared value"
DIM bd(2), c
c = 1.25
PRINT c
bd(2) = "dim list"
PRINT "["; bd(2); "]"; LEN(bd(2))
swap_test
sub1
sub1
sub1
PRINT "["; bsh; "]"
ERASE bd
PRINT "["; bd(2); "]"; LEN(bd(2))
DIM e AS STRING * 6
e = "explicit"
PRINT "["; e; "]"; LEN(e)
DIM bx AS STRING
bx = "plain variable length string"
PRINT "["; bx; "]"; LEN(bx)
DIM by AS LONG
by = 5
PRINT by
SYSTEM

SUB sub1
    STATIC bst
    bst = bst + "k"
    PRINT "["; bst; "]"; LEN(bst)
    bsh = "set in sub1"
END SUB

SUB swap_test
    DIM bw, bz
    bw = "first"
    bz = "second"
    SWAP bw, bz
    PRINT "["; bw; "]["; bz; "]"
    bsh = "shared in sub"
END SUB
