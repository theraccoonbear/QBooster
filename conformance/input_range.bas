' Argument ranges of the device and key functions with no window: the error each out-of-range call raises
$CONSOLE:ONLY
DIM r AS LONG, e AS LONG, s AS STRING
ON ERROR GOTO oops
PRINT "keydown"
e = 0: r = _KEYDOWN(0): PRINT "0:"; r; e
e = 0: r = _KEYDOWN(-1): PRINT "-1:"; r; e
e = 0: r = _KEYDOWN(1): PRINT "1:"; r; e
e = 0: r = _KEYDOWN(100000): PRINT "100000:"; r; e
e = 0: r = _KEYDOWN(-100000): PRINT "-100000:"; r; e
PRINT "device"
e = 0: s = _DEVICE$(0): PRINT "0:"; s; e
e = 0: s = _DEVICE$(3): PRINT "3:"; s; e
e = 0: s = _DEVICE$(-1): PRINT "-1:"; s; e
PRINT "last"
e = 0: r = _LASTBUTTON(0): PRINT "b0:"; r; e
e = 0: r = _LASTBUTTON(3): PRINT "b3:"; r; e
e = 0: r = _LASTAXIS(0): PRINT "a0:"; r; e
e = 0: r = _LASTAXIS(3): PRINT "a3:"; r; e
e = 0: r = _LASTWHEEL(1): PRINT "w1:"; r; e
e = 0: r = _LASTWHEEL(2): PRINT "w2:"; r; e
e = 0: r = _LASTWHEEL(3): PRINT "w3:"; r; e
PRINT "before deviceinput"
e = 0: r = _BUTTON(1): PRINT "button1:"; r; e
e = 0: r = _BUTTON(0): PRINT "button0:"; r; e
e = 0: r = _AXIS(1): PRINT "axis1:"; r; e
e = 0: r = _AXIS(0): PRINT "axis0:"; r; e
e = 0: r = _WHEEL(1): PRINT "wheel1:"; r; e
PRINT "after deviceinput"
r = _DEVICEINPUT: PRINT r
e = 0: r = _BUTTON(1): PRINT "button1:"; r; e
e = 0: r = _AXIS(1): PRINT "axis1:"; r; e
e = 0: r = _BUTTON(2): PRINT "button2:"; r; e
e = 0: r = _AXIS(3): PRINT "axis3:"; r; e
e = 0: r = _WHEEL(1): PRINT "wheel1:"; r; e
e = 0: r = _DEVICEINPUT(1): PRINT "di1:"; r; e
e = 0: r = _DEVICEINPUT(2): PRINT "di2:"; r; e
e = 0: r = _DEVICEINPUT(3): PRINT "di3:"; r; e
SYSTEM
oops:
e = ERR
RESUME NEXT
