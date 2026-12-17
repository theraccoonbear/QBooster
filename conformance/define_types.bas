' _DEFINE letters AS type for every numeric type, _UNSIGNED included, STRING, and the _ letter
$CONSOLE:ONLY
_DEFINE A AS _BYTE
a = 200: PRINT a
_DEFINE B AS _UNSIGNED _BYTE
b = -1: PRINT b
_DEFINE C-D AS INTEGER
c = 40000: d = 2.5: PRINT c; d
_DEFINE E AS _UNSIGNED INTEGER
e = -1: PRINT e
_DEFINE F, G AS LONG
f = 3000000000: g = 1.5: PRINT f; g
_DEFINE H AS _UNSIGNED LONG
h = -1: PRINT h
_DEFINE I AS _INTEGER64
i = 2 ^ 40: PRINT i
_DEFINE J AS _UNSIGNED _INTEGER64
j = -1: PRINT j
_DEFINE K AS SINGLE
k = 1 / 3: PRINT k
_DEFINE L AS DOUBLE
l = 1 / 3: PRINT l
_DEFINE M AS _FLOAT
m = 2.5: PRINT m
_DEFINE N AS STRING
n = "string": PRINT n
_DEFINE O AS _OFFSET
o = -1: PRINT o
_DEFINE P AS _UNSIGNED _OFFSET
p = 5: PRINT p
_define q - r as _unsigned long
q = -2: r = 7.5: PRINT q; r
' _ is the first letter of a name that starts with two underscores
_DEFINE _ AS LONG
__x = 2.5: PRINT __x
' a later _DEFINE replaces an earlier one for its letters only
_DEFINE A-B AS INTEGER
a = 200: b = -1: PRINT a; b; c
SYSTEM
