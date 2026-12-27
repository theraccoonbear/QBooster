' TYPE ... END TYPE inside a SUB and a FUNCTION: the TYPE is usable there, and also after the procedure and in other procedures
$CONSOLE:ONLY
DIM m AS inner
m.k = 5
PRINT m.k
First
PRINT Second&(3)
Third
SYSTEM

SUB First
    TYPE inner
        k AS LONG
        s AS STRING * 3
    END TYPE
    DIM v AS inner
    v.k = 7: v.s = "abcdef"
    PRINT v.k; v.s
END SUB

FUNCTION Second& (n&)
    DIM w AS inner
    w.k = n& * 2
    Second& = w.k
END FUNCTION

SUB Third
    TYPE other
        z AS DOUBLE
    END TYPE
    DIM o AS other
    o.z = 1.5
    PRINT o.z
END SUB
