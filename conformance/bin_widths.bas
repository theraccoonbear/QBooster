' _BIN$ of every integer width as variables, literals and expressions (negative values keep the type's width, a 64-bit non-variable none), of unsigned values, and of floats including error 6
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM o AS _OFFSET, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
b = -1: ub = 255: i = -1: ui = 65535: l = -1: ul = 4294967295: q = -1: uq = 18446744073709551615: o = -2
PRINT _BIN$(b); " "; _BIN$(ub); " "; _BIN$(i); " "; _BIN$(ui)
PRINT _BIN$(l); " "; _BIN$(ul)
PRINT _BIN$(q); " "; _BIN$(uq)
PRINT _BIN$(o)
b = -128: i = -32768: l = -2147483648
PRINT _BIN$(b); " "; _BIN$(i); " "; _BIN$(l)
b = -2: i = -2: l = -2
PRINT _BIN$(b); " "; _BIN$(i); " "; _BIN$(l)
PRINT "["; _BIN$(0); "]["; _BIN$(1); "]["; _BIN$(5); "]["; _BIN$(255); "]["; _BIN$(&H8000); "]"
PRINT "["; _BIN$(-1); "]["; _BIN$(-1%%); "]["; _BIN$(-1&); "]["; _BIN$(-1&&); "]["; _BIN$(-2147483648); "]"
PRINT "["; _BIN$(-40000); "]["; _BIN$(-70000&&); "]["; _BIN$(q - 1); "]["; _BIN$(b * 1); "]"
PRINT "["; _BIN$(70000~%); "]["; _BIN$(uq - 1); "]["; _BIN$(9223372036854775807); "]"
s = 5.5: d = -2.5: f = 6.5
PRINT "["; _BIN$(s); "]["; _BIN$(d); "]["; _BIN$(f); "]["; _BIN$(-1.5); "]["; _BIN$(-100000.4#); "]"
PRINT "["; _BIN$(1D+18); "]["; _BIN$(-1D+18); "]"
PRINT "["; _BIN$(1D+19); "]"
PRINT "["; _BIN$(-1D+19); "]"
PRINT "["; _BIN$(9.223372036854776D+18); "]"
SYSTEM
bad:
PRINT "(error"; ERR; ")";
RESUME NEXT
