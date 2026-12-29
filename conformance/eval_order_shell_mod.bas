' MOD by zero ends the program before an operand on its left runs a command (docs/adr/1825-operands-of-statements-in-order.md)
' fatal: Runtime error: Division by zero
' requires: shell
$CONSOLE:ONLY
DEFLNG A-Z
PRINT "before"
_DEST _NEWIMAGE(8, 8, 32)
PSET (SHELL("echo the command ran"), 5 MOD z)
_DEST _CONSOLE
PRINT "not reached"
SYSTEM
