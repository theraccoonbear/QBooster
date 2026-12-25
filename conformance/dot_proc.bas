' Dotted SUB and FUNCTION names and parameter names: CALL, a call statement without CALL, a result variable, suffixes, recursion
$CONSOLE:ONLY
DIM SHARED tot.n AS LONG
Open.Files 1
CALL Open.Files(2)
PRINT Calc.Sum%(3, 4); Calc.Sum%(10, 20)
PRINT Name.Of$(5); Fact.R&(5)
Mix 2, "s"
PRINT tot.n
SYSTEM

SUB Open.Files (n AS LONG)
    tot.n = tot.n + n
    PRINT "open"; n
END SUB

FUNCTION Calc.Sum% (a%, b%)
    Calc.Sum% = a% + b%
END FUNCTION

FUNCTION Name.Of$ (k)
    IF k > 3 THEN
        Name.Of$ = "big"
        EXIT FUNCTION
    END IF
    Name.Of$ = "small"
END FUNCTION

FUNCTION Fact.R& (n&)
    IF n& <= 1 THEN Fact.R& = 1 ELSE Fact.R& = n& * Fact.R&(n& - 1)
END FUNCTION

SUB Mix (p.a AS LONG, p.s AS STRING)
    PRINT p.a; p.s
    p.a = 99
END SUB
