' _CV(_FLOAT, _MK$(_FLOAT, 0.1)) compared with the _FLOAT literal 0.1## and the DOUBLE literal 0.1: shows the 64-bit mantissa of x87 extended precision
' requires: x87-long-double
$CONSOLE:ONLY
Print _CV(_FLOAT, _MK$(_FLOAT, 0.1)) = 0.1##; _CV(_FLOAT, _MK$(_FLOAT, 0.1)) = 0.1
Print _CV(_FLOAT, _MK$(_FLOAT, 0.1##)) = 0.1##; _CV(_FLOAT, _MK$(_FLOAT, 0.1##)) = 0.1
SYSTEM
