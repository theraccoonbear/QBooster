' _DEFINE ... AS STRING * n: letter ranges and the underscore, redefinition, zero-padded lengths, DEFSTR, and the names in expressions, statements and calls
$CONSOLE:ONLY
_DEFINE A-C AS STRING * 2
_DEFINE _ AS STRING * 007
_DEFINE E AS STRING * 1
DEFSTR F
aa = "xyz": bb = "1": cc = "ABCDE"
PRINT "["; aa; "]["; bb; "]["; cc; "]"; LEN(aa); LEN(bb); LEN(cc)
__x = "underscore name"
PRINT "["; __x; "]"; LEN(__x)
e = "tall"
PRINT "["; e; "]"; LEN(e)
fs = "defstr is variable length"
PRINT "["; fs; "]"; LEN(fs)
_DEFINE C AS LONG
cc = 77
PRINT cc
cd = 5.5
PRINT cd
_DEFINE E AS STRING * 3
ea = "later"
PRINT "["; ea; "]"; LEN(ea)
PRINT "["; e; "]"; LEN(e)

PRINT "operators"
aa = "q"
PRINT "["; aa + "rst"; "]"; LEN(aa + "rst")
PRINT aa = "q "; aa = "q"; aa < "r"; aa <> "q "
PRINT LEFT$(aa, 1); RIGHT$(aa, 1); MID$(aa, 2); ASC(aa); UCASE$("a" + aa)
MID$(aa, 1) = "zy!"
PRINT "["; aa; "]"
bb = "x"
SWAP aa, bb
PRINT "["; aa; "]["; bb; "]"
SWAP aa, fs
PRINT "["; aa; "]["; fs; "]"
aa = STR$(1234)
PRINT "["; aa; "]"
aa = CHR$(65) + CHR$(66) + CHR$(67)
PRINT "["; aa; "]"
aa = SPACE$(5)
PRINT "["; aa; "]"
READ aa, bb
DATA ab, cd
PRINT aa; bb
FOR i = 1 TO 3
    aa = STR$(i) + "00"
    PRINT aa;
NEXT
PRINT
sw$ = "outer"
passit aa
PRINT "["; aa; "]"
passit2 aa, bb
PRINT "["; aa; "]["; bb; "]"
PRINT "["; fnx(aa); "]"

PRINT "explicit DIM beside the definition"
_DEFINE S AS STRING * 4
DIM s AS STRING * 6
s = "explicit"
PRINT "["; s; "]"; LEN(s)
s$ = "same variable"
PRINT "["; s; "]"; LEN(s); "["; s$; "]"
DIM t AS STRING
t = "plain"
PRINT "["; t; "]"; LEN(t)
SYSTEM

SUB passit (x$)
    PRINT "["; x$; "]"; LEN(x$)
    x$ = "changed in sub"
    PRINT "["; x$; "]"
END SUB

SUB passit2 (aa, bb)
    PRINT "["; aa; "]["; bb; "]"; LEN(aa); LEN(bb)
    aa = "long string value"
    PRINT "["; aa; "]"; LEN(aa)
    SHARED sw$
    PRINT sw$
    ex = "12345"
    PRINT "["; ex; "]"; LEN(ex)
    ba = "12345"
    PRINT "["; ba; "]"; LEN(ba)
END SUB

FUNCTION fnx$ (a$)
    fnx$ = a$ + "!"
END FUNCTION
