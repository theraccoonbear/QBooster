' expect: conformance/errors/wave_four_args.bas:4: error: _WAVE needs a voice, a _BYTE array and optionally a frame count
$CONSOLE:ONLY
DIM x(1 TO 8) AS _BYTE
_WAVE 1, x(), 2, 3
SYSTEM
