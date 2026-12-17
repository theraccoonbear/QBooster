' _TOSTR$ of the NaN of INF - INF as SINGLE and DOUBLE: %G writes the sign bit the CPU gives an invalid operation's result
' requires: x86-default-nan
$CONSOLE:ONLY
DIM s AS SINGLE, d AS DOUBLE
s = 1E+38: s = s * 10: s = s - s
d = 1D+308: d = d * 10: d = d - d
PRINT "["; _TOSTR$(s); "]["; _TOSTR$(d); "]["; _TOSTR$(s, 3); "]["; _TOSTR$(-d); "]"
SYSTEM
