' The output of a SHELL _DONTWAIT command goes to the program's output; the command ends with a file the program waits for, so the order is fixed
' requires: shell
$CONSOLE:ONLY
PRINT "before"
SHELL _DONTWAIT "echo from the command; echo done > do_out.part; mv do_out.part do_out"
DIM n AS INTEGER
DO WHILE NOT _FILEEXISTS("do_out") AND n < 600
    _DELAY 0.05
    n = n + 1
LOOP
PRINT "after"; _FILEEXISTS("do_out")
SYSTEM
