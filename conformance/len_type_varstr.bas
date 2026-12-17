' Probes LEN of a variable-length STRING TYPE element: the length of what it holds, in a variable, an array element and a nested TYPE
$CONSOLE:ONLY
TYPE Item
    label AS STRING
    n AS LONG
END TYPE
TYPE Box
    it AS Item
    note AS STRING
END TYPE
DIM a AS Item, b(2) AS Item, c AS Box
PRINT LEN(a.label); LEN(b(1).label); LEN(c.it.label); LEN(c.note)
a.label = "hello": b(1).label = "ab": c.it.label = "xyz1": c.note = SPACE$(40)
PRINT LEN(a.label); LEN(b(1).label); LEN(b(2).label); LEN(c.it.label); LEN(c.note)
PRINT LEN(a.n); LEN(c.it.n)
a.label = ""
PRINT LEN(a.label)
b(0).label = "zero"
PRINT LEN(b(Pick(1)).label)
ON ERROR GOTO handler
PRINT LEN(b(9).label)
PRINT "done"
SYSTEM

handler:
PRINT "error"; ERR
RESUME NEXT

FUNCTION Pick (n)
    PRINT "Pick called"
    Pick = n
END FUNCTION
