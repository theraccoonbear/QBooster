' browser: _TITLE sets the page's title (docs/adr/1337-*.md): one with a character outside ASCII before the screen exists, then, once the file "go" exists, one cut at its NUL byte, then, once "go2" exists, the empty one; prints each title, which scripts/web-test.mjs --check title compares with document.title
$CONSOLE
DIM t AS DOUBLE
_TITLE "first t" + CHR$(195) + CHR$(175) + "tle"
SCREEN _NEWIMAGE(64, 48, 32)
_DEST _CONSOLE
PRINT _TITLE$
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
t = TIMER(.001)
DO WHILE TIMER(.001) - t < 60 AND NOT _FILEEXISTS("go"): _DELAY 0.01: LOOP
_TITLE "second" + CHR$(0) + "tail"
PRINT _TITLE$
OPEN "ready2" FOR OUTPUT AS #1: CLOSE #1
t = TIMER(.001)
DO WHILE TIMER(.001) - t < 60 AND NOT _FILEEXISTS("go2"): _DELAY 0.01: LOOP
_TITLE ""
PRINT _TITLE$
SYSTEM
