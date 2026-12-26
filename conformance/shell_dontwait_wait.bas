' SHELL _DONTWAIT returns before its command ends: the command waits for a file the program makes after SHELL has returned
' requires: shell
$CONSOLE:ONLY
DECLARE SUB waitfor (f$)
DIM c$

SHELL _DONTWAIT "n=0; while [ ! -e dw_go1 ] && [ $n -lt 400 ]; do sleep 0.05; n=$((n+1)); done; if [ -e dw_go1 ]; then echo released; else echo timed out; fi > dw_out1.part; mv dw_out1.part dw_out1"
PRINT "returned 1"
OPEN "dw_go1" FOR OUTPUT AS #1
CLOSE #1
waitfor "dw_out1"

c$ = "n=0; while [ ! -e dw_go2 ] && [ $n -lt 400 ]; do sleep 0.05; n=$((n+1)); done; if [ -e dw_go2 ]; then echo released again; else echo timed out; fi > dw_out2.part; mv dw_out2.part dw_out2"
SHELL _DONTWAIT c$
PRINT "returned 2"
OPEN "dw_go2" FOR OUTPUT AS #1
CLOSE #1
waitfor "dw_out2"
SYSTEM

SUB waitfor (f$)
    DIM n AS INTEGER, l$
    DO WHILE NOT _FILEEXISTS(f$) AND n < 600
        _DELAY 0.05
        n = n + 1
    LOOP
    IF _FILEEXISTS(f$) THEN
        OPEN f$ FOR INPUT AS #2
        LINE INPUT #2, l$
        CLOSE #2
        PRINT f$; ": "; l$
    ELSE
        PRINT f$; ": never"
    END IF
END SUB
