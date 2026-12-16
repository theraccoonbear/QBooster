' expect: qbrt: not implemented: _COPYIMAGE to a hardware image (mode 33)
$CONSOLE:ONLY
DIM a AS LONG, h AS LONG
a = _NEWIMAGE(4, 4, 32)
h = _COPYIMAGE(a, 33)
PRINT h
SYSTEM
