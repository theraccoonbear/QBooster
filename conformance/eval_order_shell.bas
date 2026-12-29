' The order in which qb64pe evaluates two arguments that each run a command (docs/adr/1129-operand-evaluation-order.md)
' requires: shell
$CONSOLE:ONLY
DEFLNG A-Z
two SHELL("echo 1 >> eval_order.txt"), SHELL("echo 2 >> eval_order.txt")
two _SHELLHIDE("echo 3 >> eval_order.txt"), _SHELLHIDE("echo 4 >> eval_order.txt")
_DEST _NEWIMAGE(8, 8, 32)
PSET (SHELL("echo 5 >> eval_order.txt"), SHELL("echo 6 >> eval_order.txt"))
_DEST _CONSOLE
OPEN "eval_order.txt" FOR INPUT AS #1
WHILE NOT EOF(1): LINE INPUT #1, l$: PRINT l$;: WEND
PRINT
SYSTEM
SUB two (x, y)
    PRINT x; y
END SUB
