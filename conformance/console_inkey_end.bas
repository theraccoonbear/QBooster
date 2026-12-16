' INKEY$ in a console-only program gives no key from the console stream, and END's prompt still reads its line after it
$CONSOLE:ONLY
FOR i = 1 TO 3
    k$ = INKEY$
    PRINT i; LEN(k$)
NEXT
PRINT "end";
END
PRINT "not reached"
