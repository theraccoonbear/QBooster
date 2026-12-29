' A string element passed to a SUB that resizes, erases or refills its array: the parameter keeps the old text, and a store through it is not in the array
$CONSOLE:ONLY
DEFLNG A-Z
TYPE t
    n AS LONG
    s AS STRING
END TYPE
REDIM SHARED a(0) AS STRING, r(0) AS t
pad = 100
CALL fill(pad): CALL shrink(a(2900)): CALL after
CALL fill(pad): CALL larger(a(2900)): CALL after
pad = 0
CALL fill(pad): CALL shrink(a(2900)): CALL after
CALL fill(pad): CALL shrink(a(100)): CALL after
CALL fill(pad): CALL larger(a(2900)): CALL after
CALL fill(pad): CALL keepfew(a(2900)): CALL after
CALL fill(pad): CALL keepfew(a(100)): CALL after
CALL fill(pad): CALL keepall(a(2900)): CALL after
CALL fill(pad): CALL gone(a(2900)): CALL after
CALL fill(pad): CALL two(a(2900), a(2900), a(2901)): CALL after
CALL fill(pad): CALL outer(a(2900)): CALL after
CALL fill(pad): CALL passed(a(), a(2900)): CALL after
CALL fill(pad): CALL shrink(a(2900) + ""): CALL after
CALL fill(pad): CALL shrink(LEFT$(a(2900), 200)): CALL after
CALL fill(pad): PRINT again$(pad) = a(2900); UBOUND(a)
CALL fill(pad): PRINT RIGHT$(kept$(200) + a(2900), 9); UBOUND(a)
CALL fill(pad): CALL member(r(3).s): PRINT UBOUND(r); "["; r(3).s; "]"
CALL fill(pad): CALL memberkeep(r(3).s): PRINT UBOUND(r); "["; r(3).s; "]"
SYSTEM

SUB fill (pad)
    REDIM a(3000) AS STRING, r(20) AS t
    FOR i = 0 TO 3000: a(i) = STRING$(pad, "v") + "v" + STR$(i): NEXT
    FOR i = 0 TO 20: r(i).s = STRING$(pad, "r") + "r" + STR$(i): NEXT
END SUB

FUNCTION again$ (pad)
    REDIM a(10) AS STRING
    again$ = STRING$(pad, "v") + "v" + STR$(2900)
END FUNCTION

FUNCTION kept$ (n)
    REDIM _PRESERVE a(n) AS STRING
    kept$ = "kept"
END FUNCTION

SUB after
    IF UBOUND(a) >= 100 THEN PRINT UBOUND(a); "["; RIGHT$(a(100), 9); "]" ELSE PRINT UBOUND(a)
END SUB

SUB look (x$)
    PRINT LEN(x$); "["; RIGHT$(x$, 9); "] ";
    m = UBOUND(a): IF m > 200 THEN m = 200
    FOR i = 0 TO m: a(i) = "new" + STR$(i): NEXT
    PRINT "["; RIGHT$(x$, 9); "] ";
    x$ = "stored": PRINT x$; " ";
    x$ = STRING$(300, "q"): PRINT LEN(x$); RIGHT$(x$, 2);
END SUB

SUB shrink (x$)
    REDIM a(200) AS STRING
    CALL look(x$)
END SUB

SUB larger (x$)
    REDIM a(5000) AS STRING
    CALL look(x$)
END SUB

SUB keepfew (x$)
    REDIM _PRESERVE a(200) AS STRING
    CALL look(x$)
END SUB

SUB keepall (x$)
    REDIM _PRESERVE a(5000) AS STRING
    CALL look(x$)
END SUB

SUB gone (x$)
    ERASE a
    PRINT "["; RIGHT$(x$, 9); "] ";
    REDIM a(150) AS STRING
END SUB

SUB two (x$, y$, z$)
    REDIM a(200) AS STRING
    x$ = "both"
    PRINT x$; " "; y$; " ["; RIGHT$(z$, 9); "]";
END SUB

SUB outer (x$)
    CALL shrink(x$)
    PRINT LEN(x$);
END SUB

SUB passed (b() AS STRING, x$)
    REDIM b(200) AS STRING
    PRINT "["; RIGHT$(x$, 9); "]"; UBOUND(b);
END SUB

SUB member (x$)
    REDIM r(10) AS t
    PRINT "["; RIGHT$(x$, 9); "] ";
    x$ = "stored": PRINT x$;
END SUB

SUB memberkeep (x$)
    REDIM _PRESERVE r(10) AS t
    PRINT "["; RIGHT$(x$, 9); "] ";
    x$ = "stored": PRINT x$;
END SUB
