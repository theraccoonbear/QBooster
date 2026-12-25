' A parameter declared AS type and the same name with another type suffix in the procedure: two variables
$CONSOLE:ONLY
PRINT Both$(5)
Sub1 7
SYSTEM

FUNCTION Both$ (typ AS LONG)
    typ$ = "str"
    typ% = 3
    typ# = 1.5
    Both$ = typ$ + STR$(typ) + STR$(typ%) + STR$(typ#)
END FUNCTION

SUB Sub1 (n AS INTEGER)
    n$ = "text"
    n& = 100000
    PRINT n; n$; n&
    n = n + 1
    PRINT n; n$; n&
END SUB
