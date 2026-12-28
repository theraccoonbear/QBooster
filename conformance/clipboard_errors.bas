' _CLIPBOARD$ and _CLIPBOARDIMAGE when an argument raises an error, and handles that are not images
' clipboard
$CONSOLE:ONLY
ON ERROR GOTO trap
_CLIPBOARD$ = "kept"
_CLIPBOARD$ = MID$("abc", 0 * n + 1, -1) + CHR$(300)
PRINT "["; _CLIPBOARD$; "]"
PRINT "image:"; _CLIPBOARDIMAGE
h = _NEWIMAGE(2, 1, 32)
_CLIPBOARDIMAGE = -99
PRINT "after -99:"; _CLIPBOARDIMAGE
_CLIPBOARDIMAGE = h + ASC("")
PRINT "after an error in the argument:"; _CLIPBOARDIMAGE
_FREEIMAGE h
_CLIPBOARDIMAGE = h
PRINT "after a freed handle:"; _CLIPBOARDIMAGE
PRINT "["; _CLIPBOARD$; "]"
SYSTEM

trap:
PRINT "error"; ERR
RESUME NEXT
