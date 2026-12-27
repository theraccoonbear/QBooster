' SHELL _HIDE _DONTWAIT and SHELL _DONTWAIT _HIDE return before their command ends, as SHELL _DONTWAIT does
' requires: shell
$CONSOLE:ONLY
DECLARE SUB waitfor (f$)

SHELL _HIDE _DONTWAIT "n=0; while [ ! -e dh_go1 ] && [ $n -lt 400 ]; do sleep 0.05; n=$((n+1)); done; if [ -e dh_go1 ]; then echo released hide-dontwait; else echo timed out; fi > dh_out1.part; mv dh_out1.part dh_out1"
PRINT "returned 1"
OPEN "dh_go1" FOR OUTPUT AS #1
CLOSE #1
waitfor "dh_out1"

SHELL _DONTWAIT _HIDE "n=0; while [ ! -e dh_go2 ] && [ $n -lt 400 ]; do sleep 0.05; n=$((n+1)); done; if [ -e dh_go2 ]; then echo released dontwait-hide; else echo timed out; fi > dh_out2.part; mv dh_out2.part dh_out2"
PRINT "returned 2"
OPEN "dh_go2" FOR OUTPUT AS #1
CLOSE #1
waitfor "dh_out2"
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
