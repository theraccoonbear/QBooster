' browser: SHELL served by a function of the page (docs/adr/1711-*.md): shell.mjs does what sh does for these commands, some at once and some later, so shell.txt is the output of the program built with qb64pe; without such a function every command has no effect and gives -1 (docs/adr/1343-*.md, shell_none.txt)
$CONSOLE:ONLY
DIM SHARED t AS DOUBLE
SHELL "echo one > shell.out"
show
SHELL _HIDE "sleep 0.3; echo two > shell.out"
show
PRINT SHELL("exit 3"); _SHELLHIDE("exit 3"); SHELL("sleep 0.3; exit 4"); _SHELLHIDE("sleep 0.3; exit 4")
SHELL _DONTWAIT "sleep 0.5; echo three > shell.out"
show
t = TIMER(.001)
DO WHILE TIMER(.001) - t < 3 AND content$ <> "three": _DELAY 0.05: LOOP
show
SYSTEM

SUB show
    PRINT "["; content$; "]"
END SUB

FUNCTION content$
    DIM a AS STRING
    IF _FILEEXISTS("shell.out") THEN
        OPEN "shell.out" FOR INPUT AS #1
        IF NOT EOF(1) THEN LINE INPUT #1, a
        CLOSE #1
    END IF
    content$ = a
END FUNCTION
