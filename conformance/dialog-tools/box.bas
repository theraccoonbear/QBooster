' _MESSAGEBOX answered with keys (scripts/dialog-test.sh)
' args: ok | okcancel | yesno | yesnocancel
$CONSOLE:ONLY
OPEN "result.txt" FOR OUTPUT AS #1
FOR button = 0 TO 2
    ask button
    PRINT #1, "default"; button; _MESSAGEBOX("title " + COMMAND$, "line 1" + CHR$(10) + "line 2", COMMAND$, "warning", button)
NEXT
ask 3
PRINT #1, "Escape"; _MESSAGEBOX("title", "text", COMMAND$, "question")
ask 4
PRINT #1, "closed"; _MESSAGEBOX("title", "text", COMMAND$, "error")
ask 5
_MESSAGEBOX "title", "text"
PRINT #1, "statement"
CLOSE #1
SYSTEM

SUB ask (n)
    OPEN "ask" + LTRIM$(STR$(n)) FOR OUTPUT AS #2
    CLOSE #2
END SUB
