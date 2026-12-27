' SYSTEM with an exit code after THEN in a single-line IF, and in SELECT CASE
$CONSOLE:ONLY
DIM a AS INTEGER
a = 2
IF a = 1 THEN SYSTEM 8
SELECT CASE a
    CASE 2
        PRINT "two"
        IF a = 2 THEN SYSTEM 11
END SELECT
PRINT "not reached"
SYSTEM
