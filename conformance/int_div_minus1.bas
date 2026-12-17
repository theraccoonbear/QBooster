' \ and MOD by -1 that do not trap: types promoted to int, and a constant -1 divisor (a literal, a CONST, folded arithmetic), which g++ folds to a wrapping negation and 0
$CONSOLE:ONLY
DIM y AS _BYTE, yb AS _BYTE, i AS INTEGER, ib AS INTEGER, l AS LONG, q AS _INTEGER64
DIM o AS _OFFSET, ob AS _OFFSET
y = -128: yb = -1: i = -32768: ib = -1: l = -2147483647 - 1: q = -9223372036854775807 - 1
o = q: ob = -1
PRINT "byte:"; y \ yb; y MOD yb; y \ -1; y MOD -1
PRINT "integer:"; i \ ib; i MOD ib; i \ -1; i MOD -1
PRINT "long lit:"; l \ -1; l MOD -1
PRINT "int64 lit:"; q \ -1; q MOD -1
PRINT "offset lit:"; o \ -1; o MOD -1
PRINT "long by offset:"; l \ ob; l MOD ob
CONST M1 = -1
CONST M1L& = -1
PRINT "const:"; l \ M1; l MOD M1; q \ M1; q MOD M1; l \ M1L&; l MOD M1L&
PRINT "folded:"; l \ (0 - 1); l MOD (0 - 1); q \ (1 - 2); q MOD -(1)
SYSTEM
