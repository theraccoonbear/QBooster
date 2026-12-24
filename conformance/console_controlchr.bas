' _CONTROLCHR statement and function: the function reports the setting (0 for ON, -1 for OFF), and the console writes control characters unchanged either way
$CONSOLE:ONLY
DIM i AS LONG, s AS STRING
PRINT "start"; _CONTROLCHR
FOR i = 0 TO 1
    s = "a" + CHR$(7) + CHR$(8) + CHR$(9) + CHR$(13) + CHR$(27) + "z" + CHR$(1) + CHR$(26) + CHR$(31) + CHR$(127) + CHR$(255)
    PRINT s
    PRINT CHR$(7); "b"
    IF i = 0 THEN _CONTROLCHR OFF
    PRINT "state"; _CONTROLCHR
NEXT
_CONTROLCHR ON
PRINT "on"; _CONTROLCHR
_controlchr off
PRINT "off"; _CONTROLCHR
_CONTROLCHR OFF
PRINT "off again"; _CONTROLCHR
i = _CONTROLCHR
PRINT i; _CONTROLCHR + 1
_CONTROLCHR ON
SYSTEM
