' expect: conformance/errors/dialog_colour_three.bas:3: error: Incorrect number of arguments - Reference: _COLORCHOOSERDIALOG&([title$][, defaultRGB&])
$CONSOLE:ONLY
x~& = _COLORCHOOSERDIALOG("t", 1, 2)
SYSTEM
