' expect: conformance/errors/gfx_background_const_keep.bas:4: error: '_KEEPBACKGROUND' is not a valid variable name
$CONSOLE:ONLY
Dim k As Long
IF _PRINTMODE = _KEEPBACKGROUND THEN PRINT "keep"
