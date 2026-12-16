' REDIM _PRESERVE of a STRING array with an error pending (a failed subscript in a bound): the elements are copied to the new array
$CONSOLE:ONLY
DIM n(2) AS INTEGER
n(0) = 4
REDIM a$(1 TO 3)
a$(1) = "one": a$(2) = "two": a$(3) = "three"
ON ERROR GOTO h
REDIM _PRESERVE a$(1 TO n(9))
PRINT "1 "; LBOUND(a$); UBOUND(a$); "[" + a$(1) + "][" + a$(2) + "][" + a$(3) + "]"
REDIM _PRESERVE a$(1 TO n(0) + n(9))
PRINT "2 "; LBOUND(a$); UBOUND(a$); "[" + a$(1) + "][" + a$(2) + "][" + a$(3) + "]"
REDIM _PRESERVE a$(1 TO 3)
a$(1) = "one": a$(2) = "two": a$(3) = "three"
REDIM _PRESERVE a$(1 TO 5), b$(n(9))
PRINT "3 "; LBOUND(a$); UBOUND(a$); "[" + a$(1) + "][" + a$(2) + "][" + a$(3) + "]"
REDIM _PRESERVE b$(n(9)), a$(1 TO 6)
PRINT "4 "; LBOUND(a$); UBOUND(a$); "[" + a$(1) + "][" + a$(2) + "][" + a$(3) + "]"
REDIM m$(1 TO 2, 1 TO 2)
m$(1, 1) = "a": m$(2, 1) = "b": m$(1, 2) = "c": m$(2, 2) = "d"
REDIM _PRESERVE m$(1 TO 2, 1 TO n(9) + 1)
PRINT "5 "; UBOUND(m$, 1); UBOUND(m$, 2); "[" + m$(1, 1) + "][" + m$(2, 1) + "][" + m$(1, 2) + "][" + m$(2, 2) + "]"
SYSTEM
h:
PRINT "err"; ERR
RESUME NEXT
