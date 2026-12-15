' Probes: HEX$ and OCT$ of negative values of every integer width as variables, literals and expressions (the width libqb is given), of unsigned values, and of floats including error 6.
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM f AS _BYTE, i AS INTEGER, l AS LONG, q AS _INTEGER64, d AS _UNSIGNED _BYTE, c AS _UNSIGNED INTEGER
DIM a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64, s AS SINGLE, x AS DOUBLE, o AS _OFFSET
f = -1: i = -1: l = -1: q = -1: o = -1
PRINT "HEX$ vars -1:"; HEX$(f); " "; HEX$(i); " "; HEX$(l); " "; HEX$(q); " "; HEX$(o)
PRINT "OCT$ vars -1:"; OCT$(f); " "; OCT$(i); " "; OCT$(l); " "; OCT$(q); " "; OCT$(o)
PRINT "HEX$ lits -1:"; HEX$(-1%%); " "; HEX$(-1%); " "; HEX$(-1&); " "; HEX$(-1&&); " "; HEX$(-1~&&)
PRINT "OCT$ lits -1:"; OCT$(-1%%); " "; OCT$(-1%); " "; OCT$(-1&); " "; OCT$(-1&&); " "; OCT$(-1~&&)
PRINT "HEX$ exprs:"; HEX$(f + 0); " "; HEX$(i * 1); " "; HEX$(l - 0); " "; HEX$(q + 0); " "; HEX$(-f)
PRINT "OCT$ exprs:"; OCT$(f + 0); " "; OCT$(i * 1); " "; OCT$(l - 0); " "; OCT$(q + 0); " "; OCT$(-f)
f = -128: i = -32768: l = -2147483647 - 1: q = -4096
PRINT "HEX$ mins:"; HEX$(f); " "; HEX$(i); " "; HEX$(l); " "; HEX$(q)
PRINT "OCT$ mins:"; OCT$(f); " "; OCT$(i); " "; OCT$(l); " "; OCT$(q)
d = 255: c = 65535: a = 4294967295: b = 18446744073709551615~&&
PRINT "HEX$ unsigned:"; HEX$(d); " "; HEX$(c); " "; HEX$(a); " "; HEX$(b); " "; HEX$(b - 1); " "; HEX$(a + 0)
PRINT "OCT$ unsigned:"; OCT$(d); " "; OCT$(c); " "; OCT$(a); " "; OCT$(b); " "; OCT$(b - 1); " "; OCT$(a + 0)
PRINT "positive:"; HEX$(1234567~&); " "; OCT$(1234567~&); " "; OCT$(8); " "; OCT$(0); " "; OCT$(-8)
s = 255.5: x = -2.5
PRINT "floats:"; HEX$(s); " "; OCT$(s); " "; HEX$(x); " "; OCT$(x); " "; OCT$(1E+18)
x = 1D+19: PRINT "OCT$ 1D+19:"; OCT$(x)
x = -1D+19: PRINT "HEX$ -1D+19:"; HEX$(x)
SYSTEM
bad:
PRINT "[error"; ERR; "]";
RESUME NEXT
