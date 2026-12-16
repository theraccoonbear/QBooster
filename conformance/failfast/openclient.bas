' expect: qbrt: not implemented: _OPENCLIENT (no network on this backend)
$CONSOLE:ONLY
DIM h AS LONG
h = _OPENCLIENT("TCP/IP:7319:localhost")
CLOSE h
