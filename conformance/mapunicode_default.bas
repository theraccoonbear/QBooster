' _MAPUNICODE(n): the default code page 437 table, all 256 entries, 16 to a line in hexadecimal; the result is a LONG
$CONSOLE:ONLY
DIM r AS LONG, c AS LONG, s AS STRING, v AS LONG
FOR r = 0 TO 15
    s = ""
    FOR c = 0 TO 15
        s = s + HEX$(_MAPUNICODE(r * 16 + c)) + " "
    NEXT
    PRINT s
NEXT
v = _MAPUNICODE(1)
PRINT v; _MAPUNICODE(1) + 1; _MAPUNICODE(0); _MAPUNICODE(255)
PRINT _MAPUNICODE(1) * 2; -_MAPUNICODE(2)
PRINT LEN(STR$(_MAPUNICODE(65)))
SYSTEM
