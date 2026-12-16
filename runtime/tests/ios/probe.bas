' iOS launch probe (scripts/ios-sim-test.sh): arguments, environment, the start and current directories, a data file in the bundle, a file written to the start directory, a window presenting frames, and an exit status
$CONSOLE
DIM f AS INTEGER, s AS STRING, i AS INTEGER
_DEST _CONSOLE
PRINT "args"; _COMMANDCOUNT; "["; COMMAND$(1); "]"
PRINT "env ["; ENVIRON$("QBRT_PROBE"); "]"
PRINT "startdir in Documents "; RIGHT$(_STARTDIR$, 11) = "/Documents/"
IF _COMMANDCOUNT >= 1 THEN PRINT "argument names a file "; _FILEEXISTS(COMMAND$(1))
PRINT "data file "; _FILEEXISTS("probe.txt")
IF _FILEEXISTS("probe.txt") THEN
    f = FREEFILE
    OPEN "probe.txt" FOR INPUT AS #f
    LINE INPUT #f, s
    CLOSE #f
    PRINT "data ["; s; "]"
END IF
f = FREEFILE
OPEN _STARTDIR$ + "probe.out" FOR OUTPUT AS #f
PRINT #f, "written by the probe"
CLOSE #f
SCREEN _NEWIMAGE(320, 180, 32)
FOR i = 1 TO 120
    LINE (0, 0)-(319, 179), _RGB32(i * 2, 40, 200 - i), BF
    LINE (i, 60)-(i + 60, 120), _RGB32(255, 255, 0), BF
    _DISPLAY
    _LIMIT 60
NEXT i
_DEST _CONSOLE
PRINT "frames"; i - 1
SYSTEM 3
