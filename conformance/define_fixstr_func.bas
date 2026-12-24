' _DEFINE ... AS STRING * n: a FUNCTION whose name takes the type: the result variable inside, a result never set, array parameters, recursion
$CONSOLE:ONLY
_DEFINE P AS STRING * 3
DIM SHARED lv AS LONG, lw AS LONG
DIM arr(2) AS STRING * 3
PRINT "["; pe("a"); "]"; LEN(pe("a")); ASC(pe("a"))
PRINT "["; pl("x"); "]"; lv; lw
PRINT "["; pl("abcdef"); "]"; lv; lw
PRINT "["; pq("2"); "]"
arr(0) = "one": arr(1) = "two": arr(2) = "three"
PRINT "["; pz(arr()); "]"
PRINT "["; pn%(arr()); "]"
SYSTEM

FUNCTION pe (x AS STRING)
END FUNCTION

FUNCTION pl (x AS STRING)
    lv = LEN(x)
    pl = x
    pl = "<" + x + ">"
    lw = LEN(x + x)
END FUNCTION

FUNCTION pq (x AS STRING)
    IF VAL(x) > 0 THEN
        pq = pq(STR$(VAL(x) - 1)) + x
    ELSE
        pq = "0"
    END IF
END FUNCTION

FUNCTION pz (pa())
    pz = pa(2) + pa(0)
END FUNCTION

FUNCTION pn% (pa())
    pn% = UBOUND(pa)
END FUNCTION
