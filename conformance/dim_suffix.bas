' DIM AS types, type suffixes, the SINGLE default
$CONSOLE:ONLY
DIM i AS INTEGER, l AS LONG, s AS SINGLE, d AS DOUBLE, q AS _INTEGER64
i = 1: l = 2: s = 3.5: d = 4.25: q = 5
PRINT i; l; s; d; q
x% = 10: x& = 20: x! = 30.5: x# = 40.25: x$ = "fifty": x&& = 60
PRINT x%; x&; x!; x#; x$; x&&
y = 1 / 3: PRINT y
y! = 2: PRINT y
PRINT LEN(i); LEN(l); LEN(s); LEN(d); LEN(q)
DIM k%, m#
k% = 3: m# = 1 / 3: PRINT k%; m#
SYSTEM
