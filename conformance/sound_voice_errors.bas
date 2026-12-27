' SOUND with a voice: voices 0 to 3 are valid, anything else is error 5; the other arguments are checked as for voice 0. Prints the error number of each statement.
$CONSOLE:ONLY
DIM e AS LONG
ON ERROR GOTO handler
SOUND 440, 0, 1, 0, 1, 0, 0
PRINT "voice 0:"; e: e = 0
SOUND 440, 0, 1, 0, 1, 0, 3
PRINT "voice 3:"; e: e = 0
SOUND 440, 0, 1, 0, 1, 0, 4
PRINT "voice 4:"; e: e = 0
SOUND 440, 0, 1, 0, 1, 0, -1
PRINT "voice -1:"; e: e = 0
SOUND 440, 0, 1, 0, 1, 0, 3.6
PRINT "voice 3.6:"; e: e = 0
SOUND 440, 0, , , , , 2
PRINT "voice alone:"; e: e = 0
SOUND 440, 0, 1.5, 0, 1, 0, 2
PRINT "volume 1.5 on voice 2:"; e: e = 0
SOUND 440, 0, 1, 0, 0, 0, 1
PRINT "waveform 0 on voice 1:"; e: e = 0
SOUND 440, 0, 1, 0, 1, 0, 2 WAIT
SOUND 440, 0, 1, 0, 1, 0, 2 RESUME
PRINT "voice with WAIT and RESUME:"; e: e = 0
SYSTEM
handler:
e = ERR
RESUME NEXT
