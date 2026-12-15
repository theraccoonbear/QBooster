' Probes: _BYTE, unsigned and _INTEGER64 values in FOR counters, SUB/FUNCTION parameters (by reference and converted), FUNCTION results with ~& ~&& %% ~%% suffixes, and SELECT CASE on an unsigned selector.
$CONSOLE:ONLY
DIM a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64, d AS _UNSIGNED _BYTE, f AS _BYTE
DIM c AS _UNSIGNED INTEGER, l AS LONG, e AS _INTEGER64

FUNCTION Twice~& (v AS _UNSIGNED LONG)
    Twice~& = v * 2
END FUNCTION

FUNCTION Big~&& (v AS _UNSIGNED _INTEGER64)
    Big~&& = v + v
END FUNCTION

FUNCTION Small%% (v AS _BYTE)
    Small%% = v + 100
END FUNCTION

FUNCTION USmall~%% (v AS _UNSIGNED _BYTE)
    USmall~%% = v + 100
END FUNCTION

SUB Bump (v AS _UNSIGNED LONG, w AS _UNSIGNED _BYTE)
    v = v + 1
    w = w + 1
END SUB

SUB Show (v AS _UNSIGNED LONG)
    PRINT "show"; v
END SUB

FOR a = 4294967293 TO 4294967295
    PRINT "ulong for"; a
    IF a = 4294967295 THEN EXIT FOR
NEXT a
PRINT "after ulong for"; a
FOR a = 3 TO 1 STEP -1: PRINT a;: NEXT a
PRINT "end"; a
FOR d = 250 TO 255 STEP 2: PRINT d;: NEXT d
PRINT "ubyte end"; d
FOR f = -128 TO -126: PRINT f;: NEXT f
PRINT "byte end"; f
FOR f = 125 TO 127
    PRINT f;
    IF f = 127 THEN EXIT FOR
NEXT f
PRINT "byte top"; f
FOR c = 65533 TO 65535
    PRINT c;
    IF c = 65535 THEN EXIT FOR
NEXT c
PRINT "uint top"; c
FOR b = 18446744073709551613~&& TO 18446744073709551615~&&
    PRINT b;
    IF b = 18446744073709551615~&& THEN EXIT FOR
NEXT b
PRINT "u64 top"; b
FOR e = 9223372036854775805 TO 9223372036854775806: PRINT e;: NEXT e
PRINT "i64 end"; e
FOR a = 1 TO 2.5: PRINT a;: NEXT a
PRINT "float limit end"; a
a = 3000000000: d = 255
PRINT "Twice"; Twice~&(a); Twice~&(3000000000); Twice~&(-1)
b = 9223372036854775808~&&
PRINT "Big"; Big~&&(b); Big~&&(5); Big~&&(a)
PRINT "Small"; Small%%(27); Small%%(28); Small%%(-128)
PRINT "USmall"; USmall~%%(155); USmall~%%(156); USmall~%%(d)
a = 4294967295: d = 255
Bump a, d
PRINT "bumped"; a; d
l = -1: Show l: Show 3.7: Show -2
SELECT CASE a
CASE 0: PRINT "case zero"
CASE IS > 4000000000: PRINT "case big"
CASE ELSE: PRINT "case else"
END SELECT
a = 3000000000
SELECT CASE a
CASE -1294967296: PRINT "case negative"
CASE 2999999999 TO 3000000001: PRINT "case range"
CASE ELSE: PRINT "case else"
END SELECT
d = 200
SELECT CASE d
CASE -56: PRINT "ubyte case -56"
CASE 200: PRINT "ubyte case 200"
END SELECT
SYSTEM
