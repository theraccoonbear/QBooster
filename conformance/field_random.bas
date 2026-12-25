' FIELD with LSET, RSET, GET and PUT without a$ variable: the record buffer, field strings that follow it, errors 5, 50, 52, 54, 63 and 75, links that outlive CLOSE
$CONSOLE:ONLY
DIM a$(3), n AS LONG
ON ERROR GOTO handler
OPEN "fld.tmp" FOR RANDOM AS #1 LEN = 20
FIELD #1, 8 AS a$, 4 AS b$, 8 AS c$
LSET a$ = "abc"
RSET b$ = "xy"
LSET c$ = "12345678901"
PUT #1, 1
PRINT "["; a$; "]["; b$; "]["; c$; "]"; LEN(a$); LEN(b$); LEN(c$)
LSET a$ = "": RSET b$ = "toolong": LSET c$ = "z"
PUT #1, 2
GET #1, 1
PRINT "["; a$; "]["; b$; "]["; c$; "]"
GET #1, 2
PRINT "["; a$; "]["; b$; "]["; c$; "]"
PRINT "past the end"
GET #1, 3
PRINT LEN(a$); LEN(b$); LEN(c$); ASC(a$); ASC(c$, 8); LOF(1)
PRINT "plain assignment"
a$ = "plain"
PRINT "["; a$; "]"; LEN(a$)
LSET a$ = "q"
PRINT "["; a$; "]"; LEN(a$)
PRINT "overflow"
FIELD #1, 30 AS d$
PRINT "exact"
FIELD #1, 20 AS e$
PRINT "zero"
FIELD #1, 0 AS f$
PRINT LEN(f$)
PRINT "negative"
FIELD #1, -1 AS g$
PRINT "after a failure the rest is skipped"
FIELD #1, 30 AS h$, 5 AS i$
PRINT LEN(h$); LEN(i$)
FIELD #1, 5 AS h$, 5 AS i$
PRINT LEN(h$); LEN(i$); LEN(e$)
PRINT "rounded"
FIELD #1, 5.5 AS j$
PRINT LEN(j$)
n = 4
FIELD #1, n AS a$(1), n + 1 AS a$(2), n * 2 AS a$(3)
LSET a$(1) = "p": RSET a$(2) = "q": LSET a$(3) = "r"
PUT #1
GET #1, 1
PRINT "["; a$(1); "]["; a$(2); "]["; a$(3); "]"
GET #1
PRINT "["; a$(1); "]["; a$(2); "]["; a$(3); "]"
PRINT "record numbers"
GET #1, 0
GET #1, -1
PUT #1, 0
PUT #1, 3
PRINT LOF(1)
CLOSE
PRINT "after close"
LSET a$ = "kept"
PRINT "["; a$; "]"; LEN(a$)
OPEN "fld.tmp" FOR RANDOM AS #1 LEN = 20
GET #1
PRINT "["; a$(1); "]"; LEN(a$(1))
LSET a$(1) = "w"
PRINT "["; a$(1); "]"; LEN(a$(1))
FIELD #1, 20 AS a$(1)
GET #1, 1
PRINT LEN(a$(1)); ASC(a$(1), 1)
PRINT "refield moves the string"
FIELD #1, 10 AS a$(1)
FIELD #1, 10 AS a$(2), 10 AS a$(1)
GET #1, 2
PRINT "["; a$(1); "]["; a$(2); "]"
CLOSE
PRINT "modes"
OPEN "fld.tmp" FOR INPUT AS #1
FIELD #1, 5 AS k$
GET #1
PUT #1
CLOSE
OPEN "fld.tmp" FOR BINARY AS #1
FIELD #1, 5 AS k$
CLOSE
OPEN "fld.tmp" FOR OUTPUT AS #1
FIELD #1, 5 AS k$
CLOSE
OPEN "fld.tmp" FOR RANDOM ACCESS READ AS #1 LEN = 20
PUT #1
GET #1
CLOSE
OPEN "fld.tmp" FOR RANDOM ACCESS WRITE AS #1 LEN = 20
PUT #1
GET #1
CLOSE
PRINT "closed"
FIELD #1, 5 AS k$
FIELD #2, 5 AS k$
FIELD #0, 5 AS k$
FIELD #-1, 5 AS k$
GET #1
PUT #2, 1
KILL "fld.tmp"
SYSTEM
handler:
PRINT "error"; ERR; "on line"; _ERRORLINE
RESUME NEXT
