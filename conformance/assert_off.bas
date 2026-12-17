' _ASSERT without $ASSERTS does nothing, whatever the condition; its arguments are still evaluated
$CONSOLE:ONLY
DIM SHARED ncalls AS INTEGER
_ASSERT 0
PRINT "after _ASSERT 0"
_ASSERT 0, "not shown"
PRINT "after _ASSERT 0 with a message"
_ASSERT cond(0), msg$("m")
PRINT "ncalls:"; ncalls
_ASSERT 65536
PRINT "after _ASSERT 65536"
check 0
SYSTEM

FUNCTION cond (v)
    ncalls = ncalls + 1
    PRINT "cond"; v
    cond = v
END FUNCTION

FUNCTION msg$ (t$)
    ncalls = ncalls + 1
    PRINT "msg$ "; t$
    msg$ = t$
END FUNCTION

SUB check (n)
    _ASSERT n, "in SUB"
    PRINT "after _ASSERT in a SUB"
END SUB
