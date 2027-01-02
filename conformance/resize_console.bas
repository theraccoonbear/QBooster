' the _RESIZE family in a $CONSOLE:ONLY program: the functions' values, and the statement in each form raises no error and changes none
$CONSOLE:ONLY
ON ERROR GOTO oops
Show "start"
_RESIZE ON: Show "on"
_RESIZE OFF: Show "off"
_RESIZE ON, _STRETCH: Show "on, stretch"
_RESIZE ON, _SMOOTH: Show "on, smooth"
_RESIZE , _STRETCH: Show "stretch"
_RESIZE ON
SCREEN _NEWIMAGE(320, 200, 32): _DEST _CONSOLE: Show "screen"
SYSTEM
oops:
PRINT "error"; ERR
RESUME NEXT

SUB Show (t AS STRING)
    PRINT t; _RESIZE; _RESIZE; _RESIZEWIDTH; _RESIZEHEIGHT; "scaled"; _SCALEDWIDTH; _SCALEDHEIGHT
END SUB
