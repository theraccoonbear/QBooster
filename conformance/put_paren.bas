' PUT # of a variable in parentheses writes the variable, as without them (qb64pe accepts a variable or array element only)
$CONSOLE:ONLY
OPEN "pp.dat" FOR BINARY AS #1
a$ = "xyz": n% = 258
DIM e(2) AS STRING
e(1) = "q"
PUT #1, , (a$)
PUT #1, , (n%)
PUT #1, , (e(1))
m% = 0: b$ = SPACE$(3): c$ = " "
GET #1, 1, b$
GET #1, , m%
GET #1, , c$
PRINT b$; m%; c$; LOF(1)
CLOSE #1
KILL "pp.dat"
SYSTEM
