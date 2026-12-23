' Probes the _BIT suffixes ` ~` `n and ~`n on variables, arrays and a FUNCTION
$CONSOLE:ONLY
s` = 1: PRINT s`
u~` = 1: PRINT u~`
t`4 = 9: PRINT t`4
v~`4 = 17: PRINT v~`4
w`32 = 2147483648: PRINT w`32
DIM a`3(2)
a`3(1) = 5: PRINT a`3(1)
PRINT f(3); f(2)
SYSTEM
FUNCTION f` (n)
    f` = n
END FUNCTION
