' browser: _MESSAGEBOX between two lines of console input (docs/adr/1692-*.md; scripts/web-test-box.mjs)
$CONSOLE:ONLY
DIM a AS STRING, n AS LONG
LINE INPUT "first: ", a
n = _MESSAGEBOX("Title", a, "okcancel")
PRINT "answer"; n
LINE INPUT "second: ", a
PRINT "["; a; "]"
SYSTEM
