' the signals the program ignores, before and after a dialog, read by a command it starts (scripts/dialog-test.sh)
$CONSOLE:ONLY
OPEN "result.txt" FOR OUTPUT AS #1
SHELL "/usr/bin/grep SigIgn /proc/$PPID/status >before.txt"
PRINT #1, "["; _INPUTBOX$("t", "m", "d"); "]"
SHELL "/usr/bin/grep SigIgn /proc/$PPID/status >after.txt"
CLOSE #1
SYSTEM
