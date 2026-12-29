' END after INPUT in a console program: its prompt reads the next line, which is not echoed
' requires: console-input
$CONSOLE:ONLY
'< first
'< read by END
DIM s AS STRING
INPUT "line"; s
PRINT "["; s; "]"
END
PRINT "not reached"
