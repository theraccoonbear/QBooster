' SOUND argument errors: every out-of-range or missing argument is error 5, and valid forms raise none. Prints the error number of each statement.
$CONSOLE:ONLY
DIM e AS LONG
ON ERROR GOTO handler
SOUND
PRINT "bare SOUND:"; e: e = 0
SOUND 19.9, 1
PRINT "frequency 19.9:"; e: e = 0
SOUND 32767.5, 1
PRINT "frequency 32767.5:"; e: e = 0
SOUND -440, 1
PRINT "frequency -440:"; e: e = 0
SOUND 440, -1
PRINT "duration -1:"; e: e = 0
SOUND 440, 65535.5
PRINT "duration 65535.5:"; e: e = 0
SOUND 440, 1, -.1
PRINT "volume -.1:"; e: e = 0
SOUND 440, 1, 1.1
PRINT "volume 1.1:"; e: e = 0
SOUND 440, 1, 1, -1.1
PRINT "pan -1.1:"; e: e = 0
SOUND 440, 1, 1, 1.1
PRINT "pan 1.1:"; e: e = 0
SOUND 440, 1, 1, 0, 0
PRINT "waveform 0:"; e: e = 0
SOUND 440, 1, 1, 0, 11
PRINT "waveform 11:"; e: e = 0
SOUND 440, 1, 1, 0, -1
PRINT "waveform -1:"; e: e = 0
SOUND 440, 1, 1, 0, 9, -.1
PRINT "pulse duty -.1:"; e: e = 0
SOUND 440, 1, 1, 0, 9, 1.1
PRINT "pulse duty 1.1:"; e: e = 0
SOUND 440, 1, 1, 0, 1, 7
PRINT "parameter of another waveform:"; e: e = 0
SOUND 440, 0
PRINT "duration 0:"; e: e = 0
SOUND 0, 0
PRINT "frequency 0:"; e: e = 0
SOUND 32767, 0, 0, 1, 10, 0
PRINT "limits:"; e: e = 0
SOUND WAIT
SOUND RESUME
PRINT "WAIT, RESUME:"; e: e = 0
SOUND 440, 0 WAIT
SOUND 440, 0 RESUME
PRINT "forms with WAIT and RESUME:"; e: e = 0
SYSTEM
handler:
e = ERR
RESUME NEXT
