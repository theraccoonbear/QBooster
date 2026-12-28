' the window shows the screen while a dialog is open, and goes on after it (scripts/dialog-test.sh)
SCREEN _NEWIMAGE(200, 120, 32)
_TITLE "dialog"
LINE (0, 0)-(199, 119), _RGB32(10, 120, 200), BF
LINE (50, 30)-(149, 89), _RGB32(250, 220, 40), BF
a$ = _INPUTBOX$("t", "m", "d")
OPEN "result.txt" FOR OUTPUT AS #1
PRINT #1, a$
CLOSE #1
SYSTEM
