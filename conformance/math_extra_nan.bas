' _ACOSH and _ATANH of an out-of-domain argument: the sign of the NaN, from glibc's libm on a CPU whose default NaN is negative
' requires: x86-default-nan glibc-libm
$CONSOLE:ONLY
PRINT _ACOSH(0.5)
PRINT _ATANH(2)
SYSTEM
