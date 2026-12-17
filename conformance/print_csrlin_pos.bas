' CSRLIN and POS(n) on the console: PRINT, LOCATE and CLS leave the console page's cursor at row 1, column 1; POS evaluates and ignores its argument
$CONSOLE:ONLY
DIM i AS LONG, r AS LONG, c AS INTEGER
PRINT CSRLIN; POS(0)
PRINT "abc";
r = CSRLIN: c = POS(0)
PRINT r; c
FOR i = 1 TO 30
    PRINT i;
    IF i MOD 10 = 0 THEN PRINT
NEXT
PRINT CSRLIN; POS(1); POS(-7); POS(99999)
PRINT POS(f(3)); CSRLIN + 1
LOCATE 5, 12
PRINT CSRLIN; POS(0)
CLS
PRINT CSRLIN; POS(0)
Show
PRINT TAB(CSRLIN + 4); "|"
SYSTEM

SUB Show
    PRINT "sub"; CSRLIN; POS(0)
END SUB

FUNCTION f (n AS LONG)
    PRINT "f";
    f = n
END FUNCTION
