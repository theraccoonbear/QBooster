' Probes REDIM _PRESERVE on large STRING arrays grown and shrunk in steps: long and short texts, a changed lower bound, two dimensions, stores into kept and new elements after it, a copy of the array's text in other variables
$CONSOLE:ONLY
DEFLNG A-Z
REDIM a(1 TO 10) AS STRING
FOR i = 1 TO 10: a(i) = Text$(i): NEXT
FOR n = 510 TO 5010 STEP 500
    old = UBOUND(a)
    REDIM _PRESERVE a(1 TO n) AS STRING
    FOR i = old + 1 TO n
        IF LEN(a(i)) THEN dirty = dirty + 1
        a(i) = Text$(i)
    NEXT
NEXT
PRINT dirty; UBOUND(a); Bad(1, 5010, 0)
keep$ = a(4999)
REDIM _PRESERVE a(1 TO 3000) AS STRING
PRINT Bad(1, 3000, 0); LEN(keep$); keep$ = Text$(4999)
REDIM _PRESERVE a(1 TO 5000) AS STRING
FOR i = 3001 TO 5000: IF LEN(a(i)) THEN dirty = dirty + 1
NEXT
PRINT dirty; Bad(1, 3000, 0)
REDIM _PRESERVE a(0 TO 2999) AS STRING
PRINT LBOUND(a); UBOUND(a); Bad(0, 2999, 1)
a(0) = a(0) + "+": a(7) = "": a(8) = STRING$(1000, "l"): a(9) = "s"
REDIM _PRESERVE a(0 TO 3000) AS STRING
PRINT a(0); LEN(a(7)); LEN(a(8)); a(9); LEN(a(3000)); Bad(10, 2999, 1)

REDIM m(1 TO 100, 1 TO 3) AS STRING
FOR j = 1 TO 3: FOR i = 1 TO 100: m(i, j) = Text$(i * 10 + j): NEXT: NEXT
REDIM _PRESERVE m(1 TO 100, 1 TO 40) AS STRING
wrong = 0
FOR j = 1 TO 40: FOR i = 1 TO 100
        IF j <= 3 THEN want$ = Text$(i * 10 + j) ELSE want$ = ""
        IF m(i, j) <> want$ THEN wrong = wrong + 1
NEXT: NEXT
PRINT wrong
REDIM _PRESERVE m(1 TO 30, 1 TO 5) AS STRING
PRINT m(1, 1) = Text$(11); m(30, 1) = Text$(301); m(1, 4) = Text$(911); m(1, 5) = Text$(212)

ON ERROR GOTO h
zero = 0
REDIM _PRESERVE a(1 TO zero) AS STRING
REDIM _PRESERVE a(1 TO 3) AS STRING
PRINT UBOUND(a); "["; a(1); "]["; a(2); "]["; a(3); "]"
SYSTEM

h:
PRINT "error"; ERR
RESUME NEXT

FUNCTION Text$ (i)
    IF i MOD 7 = 0 THEN Text$ = STRING$(60 + i MOD 40, 65 + i MOD 26) + STR$(i) ELSE Text$ = "t" + STR$(i)
END FUNCTION

FUNCTION Bad (first, last, shift)
    SHARED a() AS STRING
    FOR i = first TO last
        IF a(i) <> Text$(i + shift) THEN n = n + 1
    NEXT
    Bad = n
END FUNCTION
