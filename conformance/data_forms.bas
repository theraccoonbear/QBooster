' Probes: how DATA lines are split and READ parses them: ':' ends a DATA line, an apostrophe is not a comment, an empty DATA, whitespace around items, quotes inside unquoted text, a missing closing quote, DATA in a SUB, hex/octal/binary and exponent forms, type-suffix characters, rounding per type, overflow, syntax errors that keep the position, and RESTORE to labels that are numbers, inside SUBs, or not followed by DATA.
$CONSOLE:ONLY
DIM s AS STRING, l AS LONG, d AS DOUBLE, i AS INTEGER, f AS SINGLE, q AS _INTEGER64, k AS INTEGER, bad AS INTEGER

ON ERROR GOTO Trap

PRINT "colon ends data"
RESTORE colon1
READ s, l
PRINT "["; s; "]"; l
READ s
PRINT "["; s; "]"
PRINT "apostrophe is not a comment"
RESTORE cmt
READ s, l
PRINT "["; s; "]"; l
READ s
PRINT "["; s; "]"
READ s
PRINT "["; s; "]"
PRINT "empty data"
RESTORE emptyd
READ s, l
PRINT "["; s; "]"; l
READ s
PRINT "["; s; "]"
PRINT "whitespace and quotes"
RESTORE ws
FOR k = 1 TO 6
    READ s
    PRINT "["; s; "]"
NEXT
PRINT "radix and exponent"
RESTORE radix
READ i
PRINT i
READ l
PRINT l
READ q
PRINT q
READ d
PRINT d
READ d
PRINT d
READ d
PRINT d
READ d
PRINT d
READ f
PRINT f
READ d
PRINT d
READ i
PRINT i
READ l
PRINT l
READ l
PRINT l
READ s
PRINT s
PRINT "signs and spaces"
bad = 0
RESTORE signs
FOR k = 1 TO 5
    READ i
    PRINT "i"; i;
    GOSUB skip
NEXT
PRINT "suffix characters"
RESTORE suffixes
READ i
PRINT i
READ d
PRINT d
READ l
PRINT l
PRINT "rounding"
RESTORE round
FOR k = 1 TO 4
    READ i
    PRINT i;
NEXT
PRINT
FOR k = 1 TO 4
    READ l
    PRINT l;
NEXT
PRINT
FOR k = 1 TO 4
    READ q
    PRINT q;
NEXT
PRINT
FOR k = 1 TO 4
    READ d
    PRINT d;
NEXT
PRINT
PRINT "overflow"
bad = 0
RESTORE over
READ i
PRINT "i"; i
GOSUB skip
READ i
PRINT "i"; i
GOSUB skip
READ l
PRINT "l"; l
GOSUB skip
READ l
PRINT "l"; l
GOSUB skip
READ q
PRINT "q"; q
GOSUB skip
READ q
PRINT "q"; q
GOSUB skip
READ f
PRINT "f"; f
GOSUB skip
READ d
PRINT "d"; d
GOSUB skip
READ f
PRINT "f"; f
GOSUB skip
READ d
PRINT "d"; d
GOSUB skip
READ q
PRINT "q"; q
GOSUB skip
PRINT "a failed READ skips the rest of its variables"
RESTORE synt
READ i, s
PRINT "i"; i; "["; s; "]"
READ s
PRINT "["; s; "]"
READ s
PRINT "["; s; "]"
PRINT "syntax error keeps the position"
RESTORE synt
READ i
PRINT "i"; i
READ s
PRINT "s ["; s; "]"
READ i
PRINT "i"; i
READ s
PRINT "s ["; s; "]"
PRINT "restore to numbers and other scopes"
RESTORE 500
READ s
PRINT s
RESTORE inproc
READ s
PRINT s
ReadInProc
RESTORE nodata
READ s
PRINT s
RESTORE tail
READ s
PRINT "after tail "; s
PRINT "read in a sub continues the stream"
RESTORE streamstart
READ s
PRINT s
ReadInProc
READ s
PRINT s
PRINT "string items into numbers and back"
RESTORE mixed
READ s, l
PRINT s; l
READ s
PRINT s
PRINT "end"
SYSTEM

Trap:
PRINT "  error"; ERR
bad = -1
RESUME NEXT

skip:
IF bad THEN
    READ s
    PRINT "  bad item ["; s; "]"
    bad = 0
END IF
READ s
PRINT "  ["; s; "]"
RETURN

colon1:
DATA "a", 5 : PRINT "not data": DATA ignored
cmt:
DATA hello, 7 ' a comment
DATA "after comment"
emptyd:
DATA
DATA , "x"
ws:
DATA   spaced out  ,  "quoted"  , it's, say "hi", "unclosed
DATA "left" , right
radix:
DATA &H1F, &O17, &B101, 1.5e2, 1d2, 12.5E-1, 0.5, .25, &HFFFF, &HFFFF, &H80000000, &HFFFFFFFFF
signs:
DATA +5, skip1, 5 , skip2, -&H1, skip3, 1 2, skip4, 5-3, skip5
suffixes:
DATA 5%, 3.5!, 7&
round:
DATA 2.5, 3.5, -2.5, -3.5
DATA 2.5, 3.5, -2.5, -3.5
DATA 2.5, 3.5, -2.5, -3.5
DATA 2.5, 3.5, -2.5, -3.5
over:
DATA 40000, k1
DATA -40000, k2
DATA 3000000000, k3
DATA -3000000000, k4
DATA 9223372036854775807, k5
DATA 99999999999999999999, k6
DATA 1e39, k7
DATA 1e309, k8
DATA 3e38, k9
DATA 1e308, k10
DATA -9223372036854775808, k11
synt:
DATA 12abc, tail text
DATA 5, x
500 DATA at500
nodata:
PRINT "label before code"
DATA after code
tail:
streamstart:
DATA one, two, three
mixed:
DATA abc, 12, 3.5

SUB ReadInProc
    DIM t AS STRING
    READ t
    PRINT "  in sub: "; t
END SUB

SUB HoldsData
    inproc:
    DATA insub
END SUB
