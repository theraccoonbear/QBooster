' Probes ERASE, REDIM and REDIM _PRESERVE of an array element of a TYPE whose TYPE array subscript fails: error 9, then element 0 is cleared, except by _PRESERVE
$CONSOLE:ONLY
TYPE T
    a(0 TO 3) AS LONG
    s(1 TO 2) AS STRING
END TYPE
DIM u(1) AS T
DIM k AS LONG
ON ERROR GOTO h
u(0).a(1) = 8: u(1).a(1) = 9: u(0).s(1) = "zero"
k = 5
ERASE u(k).a
PRINT "erase"; u(0).a(1); u(1).a(1)
u(0).a(1) = 8
ERASE u(k - 6).s, u(1).a
PRINT "erase list ["; u(0).s(1); "]"; u(0).a(1); u(1).a(1)
u(0).a(1) = 8: u(1).a(1) = 9
REDIM u(2).a(0 TO 3)
PRINT "redim"; u(0).a(1); u(1).a(1)
u(0).a(1) = 8: u(0).s(2) = "two"
REDIM _PRESERVE u(5).a(0 TO 3), u(7).s(1 TO 2)
PRINT "preserve"; u(0).a(1); u(0).s(2)
SYSTEM
h:
PRINT "error"; ERR
RESUME NEXT
