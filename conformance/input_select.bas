' Device selection with no window: _DEVICEINPUT(n) selects device n with no event queued, then the argument-less forms and _BUTTON, _BUTTONCHANGE, _AXIS, _WHEEL read it
$CONSOLE:ONLY
DIM r AS LONG, e AS LONG, s AS STRING, f AS SINGLE, d AS LONG
ON ERROR GOTO oops
PRINT "nothing selected"
e = 0: s = _DEVICE$: PRINT "device$:"; s; e
e = 0: r = _LASTBUTTON: PRINT "lastbutton:"; r; e
e = 0: r = _LASTAXIS: PRINT "lastaxis:"; r; e
e = 0: r = _LASTWHEEL: PRINT "lastwheel:"; r; e
e = 0: r = _BUTTONCHANGE(1): PRINT "buttonchange1:"; r; e
e = 0: r = _BUTTON: PRINT "button:"; r; e
FOR d = 1 TO 2
    PRINT "select"; d
    e = 0: r = _DEVICEINPUT(d): PRINT "deviceinput:"; r; e
    e = 0: s = _DEVICE$: PRINT "device$:"; s; e
    e = 0: r = _LASTBUTTON: PRINT "lastbutton:"; r; e
    e = 0: r = _LASTAXIS: PRINT "lastaxis:"; r; e
    e = 0: r = _LASTWHEEL: PRINT "lastwheel:"; r; e
    e = 0: r = _BUTTON: PRINT "button:"; r; e
    e = 0: r = _BUTTON(1): PRINT "button1:"; r; e
    e = 0: r = _BUTTON(3): PRINT "button3:"; r; e
    e = 0: r = _BUTTON(4): PRINT "button4:"; r; e
    e = 0: r = _BUTTON(512): PRINT "button512:"; r; e
    e = 0: r = _BUTTON(513): PRINT "button513:"; r; e
    e = 0: r = _BUTTON(0): PRINT "button0:"; r; e
    e = 0: r = _BUTTONCHANGE: PRINT "buttonchange:"; r; e
    e = 0: r = _BUTTONCHANGE(3): PRINT "buttonchange3:"; r; e
    e = 0: r = _BUTTONCHANGE(0): PRINT "buttonchange0:"; r; e
    e = 0: f = _AXIS: PRINT "axis:"; f; e
    e = 0: f = _AXIS(2): PRINT "axis2:"; f; e
    e = 0: f = _AXIS(3): PRINT "axis3:"; f; e
    e = 0: f = _WHEEL: PRINT "wheel:"; f; e
    e = 0: f = _WHEEL(3): PRINT "wheel3:"; f; e
    e = 0: f = _WHEEL(4): PRINT "wheel4:"; f; e
NEXT d
PRINT "deselect"
e = 0: r = _DEVICEINPUT: PRINT "deviceinput:"; r; e
e = 0: r = _BUTTON(1): PRINT "button1:"; r; e
e = 0: r = _LASTBUTTON: PRINT "lastbutton:"; r; e
PRINT "out of range selects"
e = 0: r = _DEVICEINPUT(5): PRINT "deviceinput5:"; r; e
e = 0: r = _BUTTON(1): PRINT "button1:"; r; e
e = 0: s = _DEVICE$: PRINT "device$:"; s; e
e = 0: r = _DEVICEINPUT(0): PRINT "deviceinput0:"; r; e
e = 0: r = _LASTAXIS: PRINT "lastaxis:"; r; e
e = 0: r = _DEVICEINPUT(1): PRINT "deviceinput1:"; r; e
e = 0: r = _DEVICEINPUT(-1): PRINT "deviceinput-1:"; r; e
e = 0: r = _LASTWHEEL: PRINT "lastwheel:"; r; e
PRINT "devices"; _DEVICES
SYSTEM
oops:
e = ERR
RESUME NEXT
