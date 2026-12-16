' PRINT USING of _FLOAT values whose digits come from the 64-bit x87 mantissa: 0.1, 1/3 and 2/3 to 20 places, and the exponent form
' requires: x87-long-double
$CONSOLE:ONLY
DIM f AS _FLOAT
f = 0.1##
PRINT USING "[#.####################]"; f
PRINT USING "[#.####################]"; 1 / 3
PRINT USING "[#.####################]"; 2 / 3
f = 1 / 3
PRINT USING "[##.###################^^^^]"; f
SYSTEM
