' WRITE # and INPUT # with _BYTE, unsigned and _OFFSET variables: ranges, error 6 for negatives and out of range values
$CONSOLE:ONLY
DIM SHARED c AS STRING
c = CHR$(13) + CHR$(10)
ON ERROR GOTO bad

SUB Make (nm AS STRING, text AS STRING)
    DIM h AS INTEGER
    h = FREEFILE
    OPEN nm FOR BINARY AS #h
    PUT #h, , text
    CLOSE #h
END SUB

DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, ui AS _UNSIGNED INTEGER, ul AS _UNSIGNED LONG, o AS _OFFSET
DIM u64 AS _UNSIGNED _INTEGER64

b = -128: ub = 255: ui = 65535: ul = 4294967295: o = -5: u64 = 4294967296
OPEN "it_int.tmp" FOR OUTPUT AS #1
WRITE #1, b, ub, ui, ul, o, u64
CLOSE #1
PRINT _READFILE$("it_int.tmp")
OPEN "it_int.tmp" FOR INPUT AS #1
b = 0: ub = 0: ui = 0: ul = 0: o = 0
INPUT #1, b, ub, ui, ul, o
PRINT b; ub; ui; ul; o
CLOSE #1

Make "it_int.tmp", "127,128,-1,256,0,65535,65536,4294967295,4294967296,2.5,3.5,-0.4,-0.6,&HFF,&H100,&HFFFF,&H10000,300" + c
OPEN "it_int.tmp" FOR INPUT AS #1
PRINT "byte:";
INPUT #1, b: PRINT b;
INPUT #1, b: PRINT b;
CLOSE #1
OPEN "it_int.tmp" FOR INPUT AS #1
PRINT
PRINT "ubyte:";
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
PRINT
PRINT "uinteger:";
INPUT #1, ui: PRINT ui;
INPUT #1, ui: PRINT ui;
PRINT
PRINT "ulong:";
INPUT #1, ul: PRINT ul;
INPUT #1, ul: PRINT ul;
PRINT
PRINT "round:";
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
PRINT
PRINT "hex:";
INPUT #1, ub: PRINT ub;
INPUT #1, ub: PRINT ub;
INPUT #1, ui: PRINT ui;
INPUT #1, ui: PRINT ui;
INPUT #1, o: PRINT o;
CLOSE #1
KILL "it_int.tmp"
SYSTEM
bad:
PRINT "  error"; ERR
RESUME NEXT
