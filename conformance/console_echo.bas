' _ECHO writes its text and a newline to the console page, whatever _DEST is, and leaves _DEST as it was
$CONSOLE:ONLY
DIM s AS STRING, img AS LONG, d AS LONG, n AS LONG
_ECHO "hello"
_ECHO "a" + "b"
_ECHO ""
_ECHO "tab" + CHR$(9) + "x"
s = "var"
_ECHO s
_ECHO s + STR$(5)
PRINT "abc";
_ECHO "after partial line"
PRINT "next"
img = _NEWIMAGE(40, 20, 32)
d = _DEST
_DEST img
_ECHO "to console"
n = (_DEST = img)
_DEST d
PRINT n; _DEST = d
_ECHO "nul" + CHR$(0) + "hidden"
_ECHO "end"
SYSTEM
