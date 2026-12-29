' What INPUT leaves as it was: _SOURCE and _DEST, _AUTODISPLAY off or on, the numbers _NEWIMAGE gives after it; INPUT on images that are not shown, and with keys of another INPUT before it; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap o
'> tap n
'> tap e
'> tap Return
'> tap t
'> tap w
'> tap o
'> tap Return
'> tap t
'> tap h
'> tap r
'> tap e
'> tap e
'> tap Return
'> tap 4
'> tap Return
DIM SHARED s AS STRING
DIM a AS STRING, i AS LONG, j AS LONG, t AS LONG
SCREEN _NEWIMAGE(160, 80, 32)
i = _NEWIMAGE(100, 50, 32)
j = _NEWIMAGE(20, 5, 0)
t = _NEWIMAGE(30, 30, 32)
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
_SOURCE t
_DEST i
INPUT "i"; a
s = s + a + STR$(_SOURCE = t) + STR$(_DEST = i) + STR$(_AUTODISPLAY) + STR$(CSRLIN) + STR$(POS(0)) + CHR$(10)
s = s + "handles" + STR$(i) + STR$(j) + STR$(t) + STR$(_NEWIMAGE(9, 9, 32)) + STR$(_NEWIMAGE(9, 9, 32)) + STR$(_NEWIMAGE(9, 9, 32)) + CHR$(10)
_DEST j
INPUT "j"; a
_SOURCE j
s = s + a + STR$(_DEST = j) + STR$(CSRLIN) + STR$(POS(0)) + STR$(SCREEN(1, 1)) + STR$(SCREEN(1, 6)) + CHR$(10)
_DEST 0
_SOURCE 0
_DISPLAY
s = s + "display" + STR$(_AUTODISPLAY)
INPUT a
s = s + " " + a + STR$(_AUTODISPLAY)
_AUTODISPLAY
INPUT i
s = s + STR$(i) + STR$(_AUTODISPLAY) + " inkey" + STR$(LEN(INKEY$)) + CHR$(10)
_DEST _CONSOLE
PRINT s
SYSTEM
