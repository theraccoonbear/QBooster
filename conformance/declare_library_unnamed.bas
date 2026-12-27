' DECLARE LIBRARY without a name: getpid, as qb64pe.bas declares it, with and without ALIAS, called as a function and as a statement operand (ADR-1592)
$CONSOLE:ONLY
DECLARE LIBRARY
    FUNCTION getpid& ()
END DECLARE

DECLARE LIBRARY
    FUNCTION my_pid& ALIAS "getpid"
END DECLARE

DIM p AS LONG, q AS LONG, r AS LONG
p = getpid&
q = getpid&
r = my_pid&
PRINT p > 0; q = p; r = p
PRINT getpid& > 0
PRINT getpid > 0
PRINT getpid = my_pid
PRINT getpid& + 1 > p
SYSTEM
