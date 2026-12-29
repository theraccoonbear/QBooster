' browser: a program with a window asks for lines on its console; the window's keys and the lines stay apart (docs/adr/1830-*.md)
$CONSOLE
DIM a AS STRING, k AS LONG, i AS LONG
SCREEN 13
LINE (0, 0)-(319, 199), 4, BF
_DEST _CONSOLE
DO UNTIL _FILEEXISTS("/tmp/go"): _LIMIT 100: LOOP
FOR i = 1 TO 2
    LINE INPUT "line: ", a
    PRINT "["; a; "]"
NEXT
DO
    _LIMIT 100
    k = _KEYHIT
    IF k THEN PRINT "key"; k
LOOP UNTIL k = 27
LINE INPUT "more: ", a
PRINT "["; a; "]"
SYSTEM
