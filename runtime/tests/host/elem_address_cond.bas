' host handshake: conditions, loops and expressions with array elements whose subscripts call a FUNCTION that resizes the array; the lines are those of conformance/elem_ref_cond, since the array keeps its elements, and qb64pe reads freed memory there (docs/adr/1822-element-address-last.md; the check that matters is the run with --sanitize address,undefined)
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    f AS STRING * 6
END TYPE
DIM SHARED how, lg$
REDIM SHARED a(300) AS LONG, d(300) AS DOUBLE, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
FOR how = 1 TO 2
    PRINT "how"; how
    CALL fill
    IF a(f(1)) = a(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF s(f(1)) = s(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) <> a(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF s(f(1)) <> s(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) < a(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF s(f(1)) < s(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) > a(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF s(f(1)) > s(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) <= a(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF s(f(1)) <= s(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) >= a(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF s(f(1)) >= s(f(2)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill: PRINT d(f(2)) = a(f(2)); r(f(2)).n = a(f(2)); x(f(2)) = s(f(2)); a(f(2)) = 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT d(f(2)) <> a(f(2)); r(f(2)).n <> a(f(2)); x(f(2)) <> s(f(2)); a(f(2)) <> 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT d(f(2)) < a(f(2)); r(f(2)).n < a(f(2)); x(f(2)) < s(f(2)); a(f(2)) < 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT d(f(2)) > a(f(2)); r(f(2)).n > a(f(2)); x(f(2)) > s(f(2)); a(f(2)) > 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT d(f(2)) <= a(f(2)); r(f(2)).n <= a(f(2)); x(f(2)) <= s(f(2)); a(f(2)) <= 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT d(f(2)) >= a(f(2)); r(f(2)).n >= a(f(2)); x(f(2)) >= s(f(2)); a(f(2)) >= 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) + a(f(2)); r(f(5)).n + r(f(2)).n; a(f(5)) + 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) - a(f(2)); r(f(5)).n - r(f(2)).n; a(f(5)) - 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) * a(f(2)); r(f(5)).n * r(f(2)).n; a(f(5)) * 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) / a(f(2)); r(f(5)).n / r(f(2)).n; a(f(5)) / 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) \ a(f(2)); r(f(5)).n \ r(f(2)).n; a(f(5)) \ 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) MOD a(f(2)); r(f(5)).n MOD r(f(2)).n; a(f(5)) MOD 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) AND a(f(2)); r(f(5)).n AND r(f(2)).n; a(f(5)) AND 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) OR a(f(2)); r(f(5)).n OR r(f(2)).n; a(f(5)) OR 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) XOR a(f(2)); r(f(5)).n XOR r(f(2)).n; a(f(5)) XOR 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) EQV a(f(2)); r(f(5)).n EQV r(f(2)).n; a(f(5)) EQV 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) IMP a(f(2)); r(f(5)).n IMP r(f(2)).n; a(f(5)) IMP 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) ^ a(f(2)); r(f(5)).n ^ r(f(2)).n; a(f(5)) ^ 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) _ANDALSO a(f(2)); r(f(5)).n _ANDALSO r(f(2)).n; a(f(5)) _ANDALSO 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT a(f(5)) _ORELSE a(f(2)); r(f(5)).n _ORELSE r(f(2)).n; a(f(5)) _ORELSE 2;: PRINT " ("; lg$; ")"
    CALL fill: PRINT -a(f(5)); NOT a(f(5)); s(f(1)) + s(f(2)); x(f(1)) + r(f(2)).f;: PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) = a(f(1)) THEN
        PRINT 1;
    ELSE
        PRINT 0;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill
    IF a(f(1)) = 0 THEN
        PRINT 1;
    ELSEIF a(f(2)) = a(f(3)) - 1 THEN
        PRINT 2;
    ELSE
        PRINT 3;
    END IF
    PRINT " ("; lg$; ")"
    CALL fill: i = 0: DO WHILE a(f(i)) < a(f(3)): i = i + 1: LOOP: PRINT i;: PRINT " ("; lg$; ")"
    CALL fill: i = 0: DO: i = i + 1: LOOP UNTIL a(f(i)) >= a(f(3)): PRINT i;: PRINT " ("; lg$; ")"
    CALL fill: i = 0: WHILE a(f(i)) <> a(f(3)): i = i + 1: WEND: PRINT i;: PRINT " ("; lg$; ")"
    CALL fill: SELECT CASE a(f(4)): CASE a(f(1)): PRINT 1;: CASE a(f(2)) TO a(f(5)): PRINT 2;: CASE IS > a(f(7)): PRINT 3;: CASE ELSE: PRINT 4;: END SELECT: PRINT " ("; lg$; ")"
    CALL fill: FOR i = a(f(1)) TO a(f(7)) STEP a(f(2)): PRINT i;: NEXT: PRINT " ("; lg$; ")"
    CALL fill: PRINT ABS(a(f(1))); LEN(s(f(1))); UCASE$(s(f(1))); _IIF(a(f(1)) < a(f(2)), a(f(3)), a(f(4)));: PRINT " ("; lg$; ")"
NEXT
SYSTEM
SUB fill
    lg$ = ""
    REDIM a(300) AS LONG, d(300) AS DOUBLE, s(300) AS STRING, x(300) AS STRING * 5, r(300) AS t
    FOR i = 0 TO 300: a(i) = i: d(i) = i + .5: s(i) = "s" + STR$(i): x(i) = "x" + STR$(i): r(i).n = i: r(i).f = "f" + STR$(i): NEXT
END SUB
SUB resize
    SELECT CASE how
        CASE 1: REDIM _PRESERVE a(400) AS LONG, d(400) AS DOUBLE, s(400) AS STRING, x(400) AS STRING * 5, r(400) AS t
        CASE 2: REDIM _PRESERVE a(100) AS LONG, d(100) AS DOUBLE, s(100) AS STRING, x(100) AS STRING * 5, r(100) AS t
    END SELECT
END SUB
FUNCTION f (n)
    lg$ = lg$ + STR$(n): CALL resize
    f = n
END FUNCTION
