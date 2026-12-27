' _WAVE: the voice must be 0 to 3 and the array must hold at least 2 frames (error 5 otherwise); a frame count is limited to the array. Prints the error number of each statement.
$CONSOLE:ONLY
DIM e AS LONG
DIM w(0 TO 7) AS _BYTE
DIM one(0 TO 0) AS _BYTE
DIM two(5 TO 6) AS _BYTE
ON ERROR GOTO handler
_WAVE 0, w()
PRINT "voice 0:"; e: e = 0
_WAVE 3, w()
PRINT "voice 3:"; e: e = 0
_WAVE 4, w()
PRINT "voice 4:"; e: e = 0
_WAVE -1, w()
PRINT "voice -1:"; e: e = 0
_WAVE 0, one()
PRINT "one frame:"; e: e = 0
_WAVE 0, two()
PRINT "two frames:"; e: e = 0
_WAVE 0, w(), 1
PRINT "frame count 1:"; e: e = 0
_WAVE 0, w(), 2
PRINT "frame count 2:"; e: e = 0
_WAVE 0, w(), 0
PRINT "frame count 0:"; e: e = 0
_WAVE 0, w(), 100
PRINT "frame count 100:"; e: e = 0
_WAVE 0, w(), -5
PRINT "frame count -5:"; e: e = 0
_WAVE 1, w
PRINT "array without parentheses:"; e: e = 0
SYSTEM
handler:
e = ERR
RESUME NEXT
