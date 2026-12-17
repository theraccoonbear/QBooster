' F (_FLOAT) exponent literals beyond the DOUBLE range, which only the x87 long double holds, and a product whose printed digits come from its x87 value (the rest is in literals_exp_forms)
' requires: x87-long-double
$CONSOLE:ONLY
x## = -1.189731495357231765F+4932
y## = 1.189731495357231765F+4932
PRINT x##; y##
PRINT 1F4932 * 10; 1F400 / 1F399; 1F-400 * 1F399
PRINT 1F4000 > 1F3999; 1F-4000 > 0; 1F-300 / 1F10; 1F300 * 1F5
CONST c## = 1F500
PRINT c## / 1F499
SYSTEM
