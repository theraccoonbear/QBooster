' _RGB, _RGBA, _RGB32 and _RGBA32 are _UNSIGNED LONG: printing, comparison with LONG and _UNSIGNED LONG, STR$, arithmetic, FUNCTION results, _RED32 family on them
$CONSOLE:ONLY
DIM a AS LONG, u AS _UNSIGNED LONG, img AS LONG
PRINT C&(1) = _RGB32(255, 0, 0), CU~&(1) = _RGB32(255, 0, 0)
a = _RGB32(255, 0, 0): u = _RGB32(255, 0, 0)
PRINT a; _RGB32(255, 0, 0); u
PRINT a = _RGB32(255, 0, 0), u = _RGB32(255, 0, 0), a = u
PRINT _RGB32(255, 0, 0) = a, _RGB32(255, 0, 0) = u
PRINT a <> _RGB32(255, 0, 0), a < _RGB32(255, 0, 0), a > _RGB32(255, 0, 0)
PRINT _RGB32(0, 0, 255) < a, _RGB32(0, 0, 255) = -16776961
PRINT STR$(_RGB32(1, 2, 3)); STR$(_RGB32(255, 255, 255)); STR$(_RGB32(0, 0, 0, 0))
PRINT _RGB32(255); _RGB32(255, 128); _RGB32(1, 2, 3, 4); _RGBA32(255, 0, 0, 255); _RGBA32(0, 0, 0, 0)
PRINT _RGB32(128, 0, 0) + 0; _RGB32(128, 0, 0) * 2; _RGB32(128, 0, 0) \ 2; -_RGB32(128, 0, 0); _RGB32(128, 0, 0) - _RGB32(255, 0, 0)
PRINT _RGB32(128, 0, 0) / 2; _RGB32(128, 0, 0) MOD 7; NOT _RGB32(128, 0, 0)
PRINT SGN(_RGB32(255, 0, 0)); ABS(_RGB32(255, 0, 0)); INT(_RGB32(255, 0, 0))
PRINT _RGB32(255, 0, 0) AND &HFF0000, _RGB32(255, 0, 0) OR 1, _RGB32(255, 0, 0) XOR u
PRINT _RED32(_RGB32(255, 1, 2)); _GREEN32(_RGB32(255, 1, 2)); _BLUE32(_RGB32(255, 1, 2)); _ALPHA32(_RGB32(255, 1, 2, 3))
PRINT _RED32(_RGBA32(255, 1, 2, 3)); _ALPHA32(_RGBA32(255, 1, 2, 3)); _ALPHA32(_RGB32(255, 1, 2))
PRINT HEX$(_RGB32(255, 0, 0)); " "; HEX$(_RGBA32(1, 2, 3, 4))
PRINT SIN(_RGB32(0, 0, 1)); SQR(_RGB32(0, 0, 1))
a = _RGB32(255, 0, 0) \ 256: PRINT a
a = _RGB32(255, 0, 0) - 1: PRINT a
u = _RGB32(255, 0, 0) - 1: PRINT u

PRINT "_RGB and _RGBA, 32-bit destination"
img = _NEWIMAGE(2, 2, 32)
_DEST img
a = _RGB(255, 0, 0): u = _RGB(255, 0, 0)
r1~& = _RGB(255, 0, 0): r2~& = _RGBA(255, 0, 0, 255)
v1 = (a = _RGB(255, 0, 0)): v2 = (u = _RGB(255, 0, 0)): v3 = (a = _RGBA(255, 0, 0, 255)): v4 = (_RGBA(255, 0, 0, 255) < 0)
s$ = STR$(_RGB(255, 0, 0)) + STR$(_RGBA(1, 2, 3, 4)) + STR$(_RGB(255, 255, 255)) + STR$(_RGBA(255, 255, 255, 255))
w1# = _RGB(255, 0, 0) + 0: w2# = _RGBA(255, 0, 0, 255) * 1
_DEST _CONSOLE
PRINT a; u; r1~&; r2~&
PRINT v1; v2; v3; v4
PRINT s$
PRINT w1#; w2#
PRINT _RGB(255, 0, 0) = _RGB32(255, 0, 0); _RGBA(1, 2, 3, 4) = _RGBA32(1, 2, 3, 4)
_FREEIMAGE img
SYSTEM

FUNCTION C& (n AS INTEGER)
    C& = _RGB32(255, n * 0, 0)
END FUNCTION

FUNCTION CU~& (n AS INTEGER)
    CU~& = _RGB32(255, n * 0, 0)
END FUNCTION
