' Probes _BIT values in arithmetic, comparisons and logic: read as int32, uint32, int64 or uint64 as qb64pe declares them
$CONSOLE:ONLY
DIM pad1 AS LONG
DIM ub64 AS _UNSIGNED _BIT * 64
DIM pad2 AS LONG
DIM b64 AS _BIT * 64
DIM pad3 AS LONG
DIM b AS _BIT, ub AS _UNSIGNED _BIT, b3 AS _BIT * 3, ub3 AS _UNSIGNED _BIT * 3, b32 AS _BIT * 32
b = -1
PRINT b + 1, b * 2, b / 2, b \ 2, -b, NOT b
ub = 1
PRINT ub + 1, ub * 2.5, ub / 2, -ub, NOT ub
b3 = -2: ub3 = 6
PRINT ub3 + b3, ub3 * 100000, b3 - 1, ub3 - 7
PRINT b = -1, ub = 1, ub > b, b3 < ub3
b3 = 3: b3 = b3 + 1: PRINT b3
PRINT b3 AND 7, b3 OR 1, b3 XOR -1, b3 MOD 3, b3 ^ 2
PRINT b3 EQV 0, b3 IMP 0
ub64 = -1
PRINT ub64 + 0, ub64 + ub64, -ub64, ub64 \ 2, ub64 * 1
b64 = 1: PRINT b64 * 2, b64 - 2
b32 = 16777217: PRINT b32 * 1.5, b32 * 1!, b32 * 1#
x = b: PRINT x
y& = ub3: PRINT y&
z% = b3: PRINT z%
SYSTEM
