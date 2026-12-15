' Probes: mixed signed/unsigned arithmetic, unsigned comparison above the signed maximum, conversion to SINGLE/DOUBLE, \ and MOD on unsigned, assignment of negatives, AND/OR/XOR/NOT and HEX$ on unsigned and 64-bit values.
$CONSOLE:ONLY
DIM a AS _UNSIGNED LONG, b AS _UNSIGNED _INTEGER64, c AS _UNSIGNED INTEGER, d AS _UNSIGNED _BYTE
DIM e AS _INTEGER64, f AS _BYTE, l AS LONG, n AS INTEGER, s AS SINGLE, db AS DOUBLE
a = 3000000000: l = -1
PRINT "cmp ulong 3e9 > 1:"; (a > 1), "3e9 > long -1:"; (a > l), "-1 < 3e9:"; (l < a)
PRINT "ulong 3e9 > 2147483647:"; (a > 2147483647), "= 3000000000:"; (a = 3000000000#)
b = 18446744073709551615~&&: e = -1
PRINT "u64 max > 1:"; (b > 1), "u64 max > i64 -1:"; (b > e), "u64 max = i64 -1:"; (b = e)
b = 9223372036854775808~&&
PRINT "u64 2^63 > i64 max:"; (b > 9223372036854775807), "u64 2^63 < 0:"; (b < 0)
c = 40000: n = -1
PRINT "uint 40000 > int -1:"; (c > n), "uint 40000 > 30000:"; (c > 30000)
d = 200: f = -56
PRINT "ubyte 200 > byte -56:"; (d > f), "ubyte 200 = byte -56:"; (d = f)
PRINT "mixed add ulong+long:"; a + l, "ulong+(-4e9):"; a + -4000000000
PRINT "mixed sub 0-ulong:"; 0 - a
PRINT "mixed mul ulong*-2:"; a * -2
PRINT "uint + int:"; c + n, "ubyte + byte:"; d + f
a = 4294967295: s = a: db = a
PRINT "ulong max to SINGLE:"; s, "to DOUBLE:"; db
b = 18446744073709551615~&&: s = b: db = b
PRINT "u64 max to SINGLE:"; s, "to DOUBLE:"; db
b = 9223372036854775808~&&: db = b: PRINT "u64 2^63 to DOUBLE:"; db
b = 12345678901234567890~&&: db = b: PRINT "u64 12345678901234567890 to DOUBLE:"; db
e = -9223372036854775807 - 1: db = e: s = e: PRINT "i64 min to DOUBLE:"; db, "SINGLE:"; s
d = 255: s = d: PRINT "ubyte 255 to SINGLE:"; s
db = 4294967295.9: a = db: PRINT "DOUBLE 4294967295.9 to ulong:"; a
db = 3000000000.5: a = db: PRINT "DOUBLE 3000000000.5 to ulong:"; a
db = 255.5: d = db: PRINT "DOUBLE 255.5 to ubyte:"; d
db = 2.5: b = db: PRINT "DOUBLE 2.5 to u64:"; b, "3.5:";: db = 3.5: b = db: PRINT b
db = 9.3E18: b = db: PRINT "DOUBLE 9.3E18 to u64:"; b
a = 4000000000
PRINT "ulong \ 3:"; a \ 3, "MOD 3:"; a MOD 3, "\ 1000:"; a \ 1000, "MOD 7:"; a MOD 7
b = 18446744073709551615~&&
PRINT "u64 \ 10:"; b \ 10, "MOD 10:"; b MOD 10, "\ 7:"; b \ 7, "MOD 1000:"; b MOD 1000
PRINT "ulong / 3:"; a / 3, "ulong / 8:"; a / 8
c = 65000: PRINT "uint \ 7:"; c \ 7, "MOD 7:"; c MOD 7
d = 250: PRINT "ubyte \ 7:"; d \ 7, "MOD 7:"; d MOD 7
l = -7: a = 7: PRINT "long -7 MOD ulong 7:"; l MOD a, "-7 \ 2:"; l \ 2
a = l: PRINT "ulong = long -7:"; a
b = e: PRINT "u64 = i64 min:"; b
l = 4294967295~&: PRINT "long = ulong max:"; l
l = 3000000000~&: PRINT "long = ulong 3e9:"; l
n = 50000~%: PRINT "int = uint 50000:"; n
f = 200~%%: PRINT "byte = ubyte 200:"; f
a = 4294967295: PRINT "AND:"; a AND 255, "AND &HF0F0F0F0:"; a AND &HF0F0F0F0~&
PRINT "OR:"; (a AND 255) OR &H1000, "XOR:"; a XOR &HFFFF0000~&
PRINT "NOT ulong 0:"; NOT CSNG(0), : a = 0: PRINT "NOT a:"; NOT a
b = 18446744073709551615~&&
PRINT "u64 AND:"; b AND 4294967296, "XOR:"; b XOR 1, "OR:"; 1 OR 9223372036854775808~&&
PRINT "u64 NOT 0:"; : b = 0: PRINT NOT b
d = 5: PRINT "ubyte NOT 5:"; NOT d
c = 5: PRINT "uint NOT 5:"; NOT c
PRINT "HEX$ ulong max:"; HEX$(4294967295~&), "ulong 3e9:"; HEX$(3000000000~&)
PRINT "HEX$ u64 max:"; HEX$(18446744073709551615~&&), "i64 min:"; HEX$(-9223372036854775807 - 1)
PRINT "HEX$ -1 long:"; HEX$(-1&), "-1 int:"; HEX$(-1%), "-1 byte:"; HEX$(-1%%), "-1 i64:"; HEX$(-1&&)
PRINT "HEX$ ubyte 255:"; HEX$(255~%%), "uint 65535:"; HEX$(65535~%), "0:"; HEX$(0~&)
b = 18446744073709551615~&&: a = 4294967295: e = -9223372036854775807 - 1
PRINT "HEX$ vars u64 max:"; HEX$(b), "ulong max:"; HEX$(a), "i64 min:"; HEX$(e)
PRINT "OCT$ vars u64 max:"; OCT$(b), "ulong max:"; OCT$(a), "255~%%:"; OCT$(255~%%)
PRINT "&H consts:"; &HFFFFFFFF, &HFFFFFFFFFFFFFFFF&&, &H8000, &HFFFF~%
PRINT "&HFFFFFFFF~&:"; &HFFFFFFFF~&, "&H80000000~&:"; &H80000000~&
SYSTEM
