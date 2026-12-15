' Infinity and signed zero (formatter state carries between calls)
$CONSOLE:ONLY
DIM z AS SINGLE
PRINT -0!; -0#
PRINT 1E+30 * 1E+10; 1.5D+300 * 1D+10; STR$(1E+30 * 1E+10)
PRINT -1E+30 * 1E+10
z = 1E+30: z = z * z: PRINT z; STR$(z)
SYSTEM
