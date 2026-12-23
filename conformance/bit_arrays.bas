' Probes _BIT arrays: stores keep the low n bits, reads sign-extend a signed element, and an element of 58 to 63 bits keeps only the bits in the 64 from its first byte
$CONSOLE:ONLY
DIM a(5) AS _BIT, ua(5) AS _UNSIGNED _BIT * 4
a(1) = 1: a(2) = 2: a(3) = -1
PRINT a(0); a(1); a(2); a(3)
ua(1) = 15: ua(2) = 16: ua(3) = -1: ua(4) = 2.5
PRINT ua(1); ua(2); ua(3); ua(4)
DIM u(2, 2) AS _UNSIGNED _BIT * 5
u(1, 1) = 40: u(2, 2) = 31
PRINT u(1, 1); u(2, 2); -u(1, 1); u(1, 1) * 1.5
DIM s3(3) AS _BIT * 3
s3(1) = -4: PRINT s3(1); -s3(1); s3(1) + 1
DIM c(10) AS _BIT * 60, d(10) AS _UNSIGNED _BIT * 58, w(10) AS _UNSIGNED _BIT * 63, v(10) AS _BIT * 61
FOR i = 0 TO 10: c(i) = -1: d(i) = -1: w(i) = -1: v(i) = -1: NEXT
FOR i = 0 TO 10: PRINT c(i); d(i); w(i); v(i): NEXT
DIM e(3) AS _BIT * 32, f(3) AS _UNSIGNED _BIT * 32
e(1) = 2147483648: f(1) = -1
PRINT e(1); f(1); -f(1)
REDIM g(2) AS _UNSIGNED _BIT * 7
g(2) = 200: PRINT g(2)
REDIM _PRESERVE g(4) AS _UNSIGNED _BIT * 7
PRINT g(2); g(4); UBOUND(g)
SYSTEM
