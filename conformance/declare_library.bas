' DECLARE LIBRARY: SUBs and FUNCTIONs with and without ALIAS, BYVAL and by-reference numbers, a STRING written in place, an _OFFSET result
$CONSOLE:ONLY
DECLARE LIBRARY "declare_library_shim"
    FUNCTION dl_add& ALIAS "dls_add" (BYVAL a AS LONG, BYVAL b AS LONG)
    SUB dl_bump ALIAS "dls_bump" (n AS LONG)
    SUB dl_fill ALIAS "dls_fill" (buf AS STRING, BYVAL n AS LONG)
    FUNCTION dl_scale&& ALIAS "dls_scale" (BYVAL v AS _INTEGER64, BYVAL f AS DOUBLE)
    FUNCTION dl_handle%& ALIAS "dls_handle"
    FUNCTION dl_half! ALIAS "dls_half" (BYVAL x AS SINGLE)
    SUB dl_negate ALIAS "dls_negate" (v AS INTEGER)
    SUB dls_tick
    FUNCTION dls_ticks&
END DECLARE

DIM n AS LONG, s AS STRING, i AS INTEGER, h AS _OFFSET, a(3) AS LONG, k AS LONG

PRINT dl_add&(2, 3); dl_add(-7, 2.5); dl_add(2147483647, 1)
n = 10
dl_bump n
PRINT n
CALL dl_bump(n)
PRINT n
dl_bump (n)
PRINT n
a(2) = 5
dl_bump a(2)
PRINT a(2)
s = SPACE$(8)
dl_fill s, 5
PRINT "["; s; "]"
s = "XY"
dl_fill s, 1
PRINT s; LEN(s)
PRINT dl_scale(1000000000000, 1.5); dl_scale(7, -0.5)
h = dl_handle
PRINT h; dl_handle%& + 1
PRINT dl_half(3); dl_half!(-1.5)
i = 42
dl_negate i
PRINT i
dls_tick
dls_tick
CALL dls_tick
PRINT dls_ticks; dls_ticks&
k = dl_add(dls_ticks, 100)
PRINT k
SYSTEM
