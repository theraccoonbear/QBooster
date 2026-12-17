' Order in which SWAP evaluates the subscripts of its two operands (FUNCTIONs with side effects), and how often
$CONSOLE:ONLY
' The order is g++'s for the C++ qb64pe 4.5.0 writes (swap_N(&left, &right)).
DIM SHARED k AS INTEGER
DIM a(9) AS LONG, s(9) AS STRING, i AS LONG
FOR i = 0 TO 9: a(i) = i: s(i) = CHR$(65 + i): NEXT
k = 0: SWAP a(F(1)), a(F(2)): PRINT k; a(1); a(2); a(3)
k = 0: SWAP s(F(1)), s(F(2)): PRINT k; s(1); s(2); s(3)
k = 0: SWAP a(F(1)), i: PRINT k; a(1); i
k = 0: SWAP i, a(F(1)): PRINT k; a(1); i
FOR i = 0 TO 9: a(i) = i: NEXT
k = 0: SWAP a(F(1) + F(1)), a(F(2) * F(2)): PRINT k; a(2); a(3); a(4); a(6); a(9)
SYSTEM

FUNCTION F% (n AS INTEGER)
    k = k * 10 + n
    PRINT "F"; n; k
    F% = n
END FUNCTION
