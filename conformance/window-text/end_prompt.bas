' A text page in a window while END waits for a key: the text, then libqb's "Press any key to continue" on the last row; the program writes "ready" and ends with END, so the pictures are of the wait (xshot ends the program) (docs/adr/1655-*.md)
' xshot: -k
SCREEN 0
COLOR 14, 1
PRINT "THANKS FOR PLAYING!"
COLOR 7, 0
PRINT "a screen in text mode"
_DELAY 0.3
OPEN "ready" FOR OUTPUT AS #9
CLOSE #9
END
