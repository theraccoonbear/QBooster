' READ into _BYTE, the _UNSIGNED types and _OFFSET: limits, hex/octal/binary items, rounding, negative and too-large items (error 6 keeps the item)
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, ui AS _UNSIGNED INTEGER, ul AS _UNSIGNED LONG
DIM uq AS _UNSIGNED _INTEGER64, o AS _OFFSET, uo AS _UNSIGNED _OFFSET, s AS STRING
ON ERROR GOTO bad

PRINT "limits"
READ b, ub, ui, ul, uq, o, uo
PRINT b; ub; ui; ul; uq; o; uo
READ b, ub, ui, ul, uq, o, uo
PRINT b; ub; ui; ul; uq; o; uo
DATA -128,255,65535,4294967295,18446744073709551615,9223372036854775807,18446744073709551615
DATA 127,0,0,0,0,-9223372036854775808,0

PRINT "radix"
READ b, ub, ui, ul, uq, o, uo
PRINT b; ub; ui; ul; uq; o; uo
READ ub, ui, ul, uq, uo
PRINT ub; ui; ul; uq; uo
DATA &HFF,&HFF,&HFFFF,&HFFFFFFFF,&HFFFFFFFFFFFFFFFF,&HFFFFFFFFFFFFFFFF,&H8000000000000000
DATA &O377,&B1111111111111111,&O37777777777,&O1777777777777777777777,&B1010

PRINT "rounding"
READ ub, ui, ul, uq, uo
PRINT ub; ui; ul; uq; uo
READ ub, ui, ul, uq, uo
PRINT ub; ui; ul; uq; uo
READ uq, uq
PRINT uq
DATA 2.5,3.5,1.5,2.5,0.5
DATA 254.5,65534.6,4294967294.4,18446744073709551614.5,1E3
DATA -0.4,7.5

PRINT "errors"
ub = 9
READ ub, s
READ s
PRINT ub; s
ub = 9
READ ub, s
READ s
PRINT ub; s
ui = 9
READ ui, s
READ s
PRINT ui; s
ul = 9
READ ul, s
READ s
PRINT ul; s
uq = 9
READ uq, s
READ s
PRINT uq; s
uq = 9
READ uq, s
READ s
PRINT uq; s
uq = 9
READ uq, s
READ s
PRINT uq; s
uo = 9
READ uo, s
READ s
PRINT uo; s
b = 9
READ b, s
READ s
PRINT b; s
o = 9
READ o, s
READ s
PRINT o; s
uq = 9
READ uq, s
READ s
PRINT uq; s
DATA -1,256,65536,-1,-1,18446744073709551616,-0.5
DATA 1E20,-129,9223372036854775808,x
PRINT "END"
SYSTEM

bad:
PRINT "error"; ERR
RESUME NEXT
