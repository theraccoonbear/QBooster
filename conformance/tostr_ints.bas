' _TOSTR$ of every integer type (variables, literals, expressions): no leading space, the digits argument ignored even when negative
$CONSOLE:ONLY
DIM b AS _BYTE, ub AS _UNSIGNED _BYTE, i AS INTEGER, ui AS _UNSIGNED INTEGER
DIM l AS LONG, ul AS _UNSIGNED LONG, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64
DIM o AS _OFFSET, uo AS _UNSIGNED _OFFSET
b = -128: ub = 255: i = -32768: ui = 65535: l = -2147483648: ul = 4294967295
q = -9223372036854775807: q = q - 1: uq = 18446744073709551615
o = -5: uo = 7
PRINT "["; _TOSTR$(b); "]["; _TOSTR$(ub); "]"
PRINT "["; _TOSTR$(i); "]["; _TOSTR$(ui); "]"
PRINT "["; _TOSTR$(l); "]["; _TOSTR$(ul); "]"
PRINT "["; _TOSTR$(q); "]["; _TOSTR$(uq); "]"
PRINT "["; _TOSTR$(o); "]["; _TOSTR$(uo); "]"
PRINT "["; _TOSTR$(0); "]["; _TOSTR$(5); "]["; _TOSTR$(-32768); "]["; _TOSTR$(-2147483648); "]"
PRINT "["; _TOSTR$(9223372036854775807); "]["; _TOSTR$(18446744073709551615); "]"
PRINT "["; _TOSTR$(70000~%); "]["; _TOSTR$(&HFFFF%); "]["; _TOSTR$(&HFF~%%); "]"
PRINT "["; _TOSTR$(i + 1); "]["; _TOSTR$(ub + ub); "]["; _TOSTR$(-ul); "]["; _TOSTR$(1~&& - 2); "]"
PRINT "["; _TOSTR$(b * 2); "]["; _TOSTR$(NOT 0); "]["; _TOSTR$(l \ 3); "]["; _TOSTR$(17 MOD 5); "]"
PRINT "["; _TOSTR$(l, 3); "]["; _TOSTR$(q, 0); "]["; _TOSTR$(ub, -1); "]["; _TOSTR$(uq, 20); "]"
PRINT "["; _TOSTR$(o, -7); "]"
PRINT LEN(_TOSTR$(12345)); LEN(_TOSTR$(-1))
SYSTEM
