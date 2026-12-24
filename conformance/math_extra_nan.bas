' _ACOSH and _ATANH of an out-of-domain argument: the sign of the NaN, which is the CPU's default NaN
' requires: x86-default-nan
$CONSOLE:ONLY
PRINT _ACOSH(0.5)
PRINT _ATANH(2)
SYSTEM
