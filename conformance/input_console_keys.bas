' Console INPUT keys: BEL is written, TAB adds spaces to the next multiple of 8, BS removes the last key (and writes the rest again), control characters 11, 12 and 28 to 31 are ignored, CR and LF each end the line
' requires: console-input
$CONSOLE:ONLY
'<x 61 62 07 63 0d
'<x 61 09 62 0d
'<x 35 09 36 0d
'<x 78 0b 0c 1c 1d 1e 1f 79 0d
'<x 61 62 63 08 08 64 0d
'<x 08 08 7a 0d
'<x 37 0d 0a 0a 38 0d
'<x 31 32 33 08 08 08 08 34 0d
'<x 22 61 22 08 62 22 0d
'<x 22 61 22 08 08 62 0d
'<x 61 7f 62 0d
'< é,ü
'<x 31 2c 32 08 08 08 33 0d
'<x 31 2c 32 08 08 33 0d
'<x 20 20 0d
'<x 31 0d 32 0d
DIM s AS STRING, t AS STRING, a AS LONG, b AS LONG, c AS LONG
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT a
PRINT "|a="; a
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT a
PRINT "|a="; a
INPUT b
PRINT "|b="; b
INPUT c
PRINT "|c="; c
INPUT a
PRINT "|a="; a
INPUT s, t
PRINT "|s=["; s; "] t=["; t; "]"
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT s, t
PRINT "|s=["; s; "] t=["; t; "]"
INPUT a, b
PRINT "|a="; a; "b="; b
INPUT s
PRINT "|s=["; s; "]"; LEN(s)
INPUT a, b
PRINT "|a="; a; "b="; b
SYSTEM
