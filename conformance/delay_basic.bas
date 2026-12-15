' Probes: _DELAY with zero, fractional, integer, expression and variable arguments, and a coarse check that it waits (timing-robust booleans only).
$CONSOLE:ONLY
DIM t AS DOUBLE, s AS SINGLE, n AS INTEGER, d AS DOUBLE

_DELAY 0
PRINT "zero"
_DELAY 0.001
PRINT "tiny"

t = TIMER
_DELAY 0.25
d = TIMER - t
PRINT "waited"; d >= .2; d < 2

s = .1
n = 1
t = TIMER
_DELAY s
_DELAY n - 1
_DELAY s * 2
d = TIMER - t
PRINT "variables"; d >= .25; d < 2

t = TIMER
_DELAY 0.4 / 2
d = TIMER - t
PRINT "expression"; d >= .15; d < 2

t = TIMER
_DELAY 1
d = TIMER - t
PRINT "integer"; d >= .9; d < 3
SYSTEM
