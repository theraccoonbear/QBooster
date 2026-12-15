' Program: bank ledger writing and reading a sequential file, with ON ERROR / RESUME for a missing file
' Pending: waits on #5 (file I/O, ON ERROR/RESUME)
$CONSOLE:ONLY
DIM SHARED errCount AS INTEGER
DIM SHARED lastErr AS INTEGER
DIM fname AS STRING, f AS INTEGER
DIM acct AS STRING, amt AS DOUBLE, bal AS DOUBLE, n AS INTEGER
DIM kind AS STRING

fname = "prog_ledger.tmp"
ON ERROR GOTO handler

PRINT "Opening missing file:"
f = FREEFILE
OPEN "prog_ledger_missing.tmp" FOR INPUT AS #f
PRINT "errors so far:"; errCount; "last code:"; lastErr

PRINT "Writing ledger:"
f = FREEFILE
OPEN fname FOR OUTPUT AS #f
WRITE #f, "alice", "deposit", 100.5
WRITE #f, "bob", "deposit", 250
WRITE #f, "alice", "withdraw", 30.25
WRITE #f, "carol", "deposit", 75
WRITE #f, "bob", "withdraw", 400
WRITE #f, "alice", "deposit", 10
CLOSE #f

PRINT "Reading ledger:"
f = FREEFILE
OPEN fname FOR INPUT AS #f
bal = 0
DO WHILE NOT EOF(f)
    INPUT #f, acct, kind, amt
    n = n + 1
    IF kind = "deposit" THEN
        bal = bal + amt
    ELSE
        bal = bal - amt
    END IF
    PRINT n; acct; " "; kind; amt; "-> total"; bal
LOOP
CLOSE #f
PRINT "records ="; n

PRINT "Appending:"
f = FREEFILE
OPEN fname FOR APPEND AS #f
WRITE #f, "dave", "deposit", 5
CLOSE #f
f = FREEFILE
OPEN fname FOR INPUT AS #f
n = 0
DIM ln AS STRING
DO WHILE NOT EOF(f)
    LINE INPUT #f, ln
    n = n + 1
    IF n > 4 THEN PRINT n; ": "; ln
LOOP
CLOSE #f
PRINT "lines ="; n

KILL fname
PRINT "Opening deleted file:"
f = FREEFILE
OPEN fname FOR INPUT AS #f
PRINT "errors:"; errCount; "last code:"; lastErr
SYSTEM

handler:
errCount = errCount + 1
lastErr = ERR
PRINT "  handler: error"; ERR
RESUME NEXT
