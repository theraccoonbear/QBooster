' Console INPUT per type: a key that makes the field invalid for its type is dropped and the text typed so far is written again; limits, signs, & notation, exponents, precision of SINGLE and DOUBLE; 64-bit &H &O &B values stay below 2^41 because qb64pe compares them with an unset limit (ADR-1290)
' requires: console-input
$CONSOLE:ONLY
'< 42
'< -17
'< 007
'< 0
'< -0
'< 2147483647
'< 2147483648
'< -2147483648
'< -2147483649
'< &HFF
'< &H7FFFFFFF
'< &HFFFFFFFF
'< &H100000000
'< &O17
'< &B101
'< &HZ
'< &
'< &H
'< -
'< 1.5
'< 1e3
'< abc
'< --
'< 5-
'< +5
'< &HFFFFFFFFF
'<
'< 32767
'< 32768
'< -32768
'< -32769
'< 65535
'< &HFFFF
'< &H10000
'<
'< 255
'< 256
'< -128
'< -129
'< 127
'< 128
'<
'< 65535
'< 4294967295
'< 4294967296
'< -5
'< &HFFFFFFFF
'< &H100000000
'<
'< 65535
'< 65536
'< -5
'< &HFFFF
'<
'< 255
'< 256
'< -5
'< &HFF
'< &HFFF
'<
'< 9223372036854775807
'< 9223372036854775808
'< -9223372036854775808
'< -9223372036854775809
'< &HFF
'< &H7FFFFFFFFF
'< &HFFFFFFFFFF
'< &H1FFFFFFFFF
'< &O7777777777777
'< &B1111111111111111111111111111111111111111
'< 00
'< -
'<
'< 18446744073709551615
'< 18446744073709551616
'< -5
'< &HFFFFFFFFFF
'< 0
'<
'< 1.5
'< -.5
'< .5
'< 5.
'< 1e10
'< 1d5
'< 1E+5
'< 1E-5
'< 1E
'< 1E+
'< 1E-
'< 3.4028235E38
'< 3.4028236E38
'< 1E39
'< 1E40
'< 1.23456789
'< 1.2345678
'< 1e-45
'< 1e-46
'< 0.0
'< 00.5
'< 0.5
'< -0
'< 1.5.2
'< 1E5E
'< 1E05
'< 1E0
'< &H10
'< &HFF
'< 0.00000000123
'< 12345678
'< 123456789
'< abc
'<
'< 1.5
'< 1D5
'< 1d-3
'< 1.7976931E308
'< 1.7976932E308
'< 1E309
'< 4.9E-324
'< 1E-325
'< 0.1234567890123456
'< 0.12345678901234567
'< 1234567890123456
'< 12345678901234567
'< -1.5E+10
'< .5D2
'< 1D
'< 5.D2
'< &HFF
'< &B11
'<
'< 123456789012345678901234567890
'< 1.5E300
'< -2.5D-300
'< 0.1
'< &HFF
'<
DIM n AS LONG, l AS LONG, i AS INTEGER, b AS _BYTE, ul AS _UNSIGNED LONG, ui AS _UNSIGNED INTEGER, ub AS _UNSIGNED _BYTE, q AS _INTEGER64, uq AS _UNSIGNED _INTEGER64, s AS SINGLE, d AS DOUBLE, f AS _FLOAT
FOR n = 1 TO 27
    INPUT l
    PRINT "|LONG"; l
NEXT
FOR n = 1 TO 8
    INPUT i
    PRINT "|INTEGER"; i
NEXT
FOR n = 1 TO 7
    INPUT b
    PRINT "|_BYTE"; b
NEXT
FOR n = 1 TO 7
    INPUT ul
    PRINT "|_UNSIGNED LONG"; ul
NEXT
FOR n = 1 TO 5
    INPUT ui
    PRINT "|_UNSIGNED INTEGER"; ui
NEXT
FOR n = 1 TO 6
    INPUT ub
    PRINT "|_UNSIGNED _BYTE"; ub
NEXT
FOR n = 1 TO 13
    INPUT q
    PRINT "|_INTEGER64"; q
NEXT
FOR n = 1 TO 6
    INPUT uq
    PRINT "|_UNSIGNED _INTEGER64"; uq
NEXT
FOR n = 1 TO 34
    INPUT s
    PRINT "|SINGLE"; s
NEXT
FOR n = 1 TO 19
    INPUT d
    PRINT "|DOUBLE"; d
NEXT
FOR n = 1 TO 6
    INPUT f
    PRINT "|_FLOAT"; f
NEXT
SYSTEM
