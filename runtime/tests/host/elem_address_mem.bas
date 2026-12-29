' host handshake: a _MEM element assigned or swapped where a FUNCTION of the same statement resizes its array; qb64pe uses freed memory in some of these (docs/adr/1822-element-address-last.md; the check that matters is the run with --sanitize address,undefined)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE u
    n AS LONG
    m AS _MEM
END TYPE
DIM SHARED how, b2 AS _MEM, b3 AS _MEM
REDIM SHARED mm(300) AS _MEM, ru(300) AS u
b2 = _MEMNEW(200): b3 = _MEMNEW(300)
FOR how = 1 TO 3
    PRINT "how"; how
    CALL fill: mm(1) = _MEMNEW(f(16)): CALL show("mm(1) = _MEMNEW(f(16))")
    CALL fill: mm(1) = mm(f(2)): CALL show("mm(1) = mm(f(2))")
    CALL fill: mm(f(1)) = mm(2): CALL show("mm(f(1)) = mm(2)")
    CALL fill: mm(f(1)) = mm(f(2)): CALL show("mm(f(1)) = mm(f(2))")
    CALL fill: ru(1).m = _MEMNEW(f(24)): CALL show("ru(1).m = _MEMNEW(f(24))")
    CALL fill: ru(1).m = mm(f(2)): CALL show("ru(1).m = mm(f(2))")
    CALL fill: ru(f(1)).m = ru(f(2)).m: CALL show("ru(f(1)).m = ru(f(2)).m")
    CALL fill: ru(f(1)) = ru(f(2)): CALL show("ru(f(1)) = ru(f(2))")
    CALL fill: SWAP mm(f(1)), mm(f(2)): CALL show("SWAP mm(f(1)), mm(f(2))")
    CALL fill: SWAP ru(f(1)).m, mm(f(2)): CALL show("SWAP ru(f(1)).m, mm(f(2))")
    CALL fill: SWAP ru(f(1)), ru(f(2)): CALL show("SWAP ru(f(1)), ru(f(2))")
NEXT
SYSTEM
SUB fill
    REDIM mm(300) AS _MEM, ru(300) AS u
    mm(2) = b2: ru(2).m = b3: ru(2).n = 2: ru(1).n = 1
END SUB
SUB show (l$)
    PRINT l$; mm(1).SIZE; mm(2).SIZE; ru(1).m.SIZE; ru(2).m.SIZE; ru(1).n; ru(2).n
END SUB
SUB resize
    SELECT CASE how
        CASE 1: REDIM _PRESERVE mm(400) AS _MEM, ru(400) AS u
        CASE 2: REDIM _PRESERVE mm(100) AS _MEM, ru(100) AS u
        CASE 3: REDIM mm(400) AS _MEM, ru(400) AS u
    END SELECT
END SUB
FUNCTION f (n)
    CALL resize
    f = n
END FUNCTION
