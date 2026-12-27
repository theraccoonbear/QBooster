' _MAPUNICODE errors: a unicode value outside 0-65535 or a character outside 0-255 is error 5 and changes nothing; an argument that already raised an error leaves the table alone and the function returns 0
$CONSOLE:ONLY
DIM a(3) AS LONG, r AS LONG, x AS LONG, n AS LONG
ON ERROR GOTO handler
_MAPUNICODE 777 TO 100
PRINT "base"; _MAPUNICODE(100)
n = 0: _MAPUNICODE -1 TO 100: PRINT "unicode -1"; n; _MAPUNICODE(100)
n = 0: _MAPUNICODE 65536 TO 100: PRINT "unicode 65536"; n; _MAPUNICODE(100)
n = 0: _MAPUNICODE 65535.6 TO 100: PRINT "unicode 65535.6"; n; _MAPUNICODE(100)
n = 0: _MAPUNICODE 5 TO -1: PRINT "ascii -1"; n; _MAPUNICODE(100)
n = 0: _MAPUNICODE 5 TO 256: PRINT "ascii 256"; n; _MAPUNICODE(100)
n = 0: _MAPUNICODE 5 TO 255.6: PRINT "ascii 255.6"; n; _MAPUNICODE(255)
n = 0: _MAPUNICODE -1 TO 256: PRINT "both bad"; n
n = 0: _MAPUNICODE 123456789 TO 100: PRINT "huge"; n; _MAPUNICODE(100)
n = 0: _MAPUNICODE 5 TO 100: PRINT "ok after"; n; _MAPUNICODE(100)
n = 0: r = _MAPUNICODE(-1): PRINT "fn -1"; n; r
n = 0: r = _MAPUNICODE(256): PRINT "fn 256"; n; r
n = 0: r = _MAPUNICODE(255.6): PRINT "fn 255.6"; n; r
n = 0: r = _MAPUNICODE(-0.4): PRINT "fn -0.4"; n; r
n = 0: r = _MAPUNICODE(100): PRINT "fn ok"; n; r
n = 0: _MAPUNICODE a(9) TO 101: PRINT "subscript in unicode"; n; _MAPUNICODE(101)
n = 0: _MAPUNICODE 888 TO a(9): PRINT "subscript in ascii"; n; _MAPUNICODE(101); _MAPUNICODE(0)
n = 0: r = 5: r = _MAPUNICODE(a(9)): PRINT "subscript in function"; n; r
SYSTEM

handler:
n = ERR
RESUME NEXT
