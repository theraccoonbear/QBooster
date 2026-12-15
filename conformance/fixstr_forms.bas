' STRING * n declaration forms and uses: CONST length, DIM SHARED, SUB-local variables (fresh NULs on every call), READ into a fixed string, a fixed string passed to a SUB and to string functions, SELECT CASE and IF on a fixed string, a fixed string built from DATA and compared after padding.
$CONSOLE:ONLY
CONST W = 6
DIM a AS STRING * W, b AS STRING * 3
DIM SHARED c AS STRING * 4
DIM s AS STRING
DIM i AS INTEGER

SUB Show (label AS STRING, v AS STRING)
    DIM k AS INTEGER
    PRINT label; ":"; LEN(v); "[";
    FOR k = 1 TO LEN(v)
        PRINT ASC(v, k);
    NEXT
    PRINT "]"
END SUB

SUB Local
    DIM t AS STRING * 3
    PRINT "local"; LEN(t); ASC(t); "["; t; "]"
    t = "q"
    PRINT "local after"; "["; t; "]"
END SUB

SUB SharedUse
    PRINT "shared in sub ["; c; "]"; LEN(c)
    c = "toolong"
    PRINT "shared set ["; c; "]"
END SUB

SUB Modify (v AS STRING)
    PRINT "in sub"; LEN(v)
    v = "abcdefghijk"
    PRINT "in sub after"; LEN(v)
END SUB

PRINT "declared"
PRINT LEN(a); LEN(b); LEN(c)
Modify b
PRINT "by reference ["; b; "]"
b = ""
Show "a initial", a
a = "xyz"
Show "a xyz", a
c = "hi"
SharedUse
PRINT "after sub ["; c; "]"
Local
Local

PRINT "READ into fixed"
RESTORE rd
READ a, b, c
PRINT "["; a; "]["; b; "]["; c; "]"
READ s
a = s
PRINT "["; a; "]"
READ a
PRINT "["; a; "]"

PRINT "uses"
a = "mid"
IF a = "mid" THEN PRINT "padded equals"
IF a = "mid   " THEN PRINT "padded equals padded"
IF a <> "mid" THEN PRINT "unreachable" ELSE PRINT "else branch"
SELECT CASE a
    CASE "mid"
        PRINT "case mid"
    CASE "mid   "
        PRINT "case padded"
    CASE ELSE
        PRINT "case else"
END SELECT
s = a + "|"
PRINT "["; s; "]"
PRINT LEN(RTRIM$(a)); LEN(LTRIM$(a)); INSTR(a, "d"); UCASE$(a); "|"
PRINT LEFT$(a, 2); "|"; MID$(a, 2, 2); "|"; RIGHT$(a, 4); "|"
PRINT STR$(LEN(a)); VAL(a)
a = "12"
PRINT VAL(a); LEN(a)
b = "x"
b = b + "yz"
PRINT "["; b; "]"
b = b + "w"
PRINT "["; b; "]"
FOR i = 1 TO 3
    b = b + "."
NEXT
PRINT "["; b; "]"
SYSTEM

rd:
DATA "abcdefghi", "hello", " p q "
DATA ten, "twelve chars!"
