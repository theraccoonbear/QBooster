' probes a parameter AS type next to one that differs by suffix or by array-ness (#591): only two AS names, or two of one type, clash
$CONSOLE:ONLY
DIM i AS INTEGER, s!, l AS LONG, t$
i = 5
s! = 6.5
l = 70000
t$ = "str"
sa i, s!
PRINT i; s!
sb s!, i
sc i, t$
sd t$, i
se i, l
sf 1, 2.5, 3.5
DIM x(2) AS SINGLE
DIM y(5) AS INTEGER
sarr x(), 3
sarr2 y(), x()
su 4, 8
SYSTEM

SUB sa (n AS INTEGER, n!)
    PRINT n; n!
    n = n + 1
    n! = n! + 1
    PRINT n; n!
END SUB

SUB sb (n!, n AS INTEGER)
    PRINT n; n!
END SUB

SUB sc (n AS INTEGER, n$)
    PRINT n; n$
END SUB

SUB sd (n$, n AS INTEGER)
    PRINT n; n$
END SUB

SUB se (n AS INTEGER, n&)
    PRINT n; n&
END SUB

FUNCTION fixup% (n AS INTEGER, n)
    fixup% = n
END FUNCTION

SUB sf (p, q!, r)
    PRINT p; q!; r
    PRINT fixup%(7, 8.5)
END SUB

SUB sarr (a() AS SINGLE, a)
    PRINT a; UBOUND(a)
END SUB

SUB sarr2 (a%(), a!())
    PRINT UBOUND(a%); UBOUND(a!)
END SUB

SUB su (n AS _UNSIGNED INTEGER, n%)
    PRINT n; n%
END SUB
