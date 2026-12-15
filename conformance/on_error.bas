' ON ERROR GOTO, RESUME NEXT, RESUME label, ERR inside the handler and after RESUME, _ERRORLINE, _ERRORMESSAGE$, errors in SUBs, FUNCTIONs and included files, ON ERROR GOTO 0
$CONSOLE:ONLY
ON ERROR GOTO handler
PRINT "start"; ERR
PRINT SQR(-1)
PRINT "after resume next"; ERR; _ERRORLINE
x$ = MID$("abc", 0)
PRINT "after mid"
ERROR 53
PRINT "after error 53"
ERROR 999
mode% = 1
ERROR 5
PRINT "not reached"
back:
PRINT "resumed at label"; ERR
mode% = 0
InSub
PRINT "after sub"
PRINT "func"; Fails%(3)
'$INCLUDE:'include/err_inc.bi'
PRINT "after include"
PRINT _ERRORMESSAGE$(53); " / "; _ERRORMESSAGE$(0); " / "; _ERRORMESSAGE$(9999); " / "; _ERRORMESSAGE$(76); " / "; _ERRORMESSAGE$(64)
ON ERROR GOTO second
ERROR 62
PRINT "after second"
ON ERROR GOTO 0
PRINT "end"
SYSTEM

handler:
PRINT "handler: err"; ERR; "line"; _ERRORLINE; "incl"; _INCLERRORLINE; "["; _INCLERRORFILE$; "] "; _ERRORMESSAGE$
IF mode% = 1 THEN RESUME back
RESUME NEXT

second:
PRINT "second handler"; ERR
RESUME NEXT

SUB InSub
    PRINT "in sub"
    ERROR 7
    PRINT "in sub after error"
END SUB

FUNCTION Fails% (n AS INTEGER)
    Fails% = n
    ERROR 6
    Fails% = n * 2
END FUNCTION
