' INPUT and LINE INPUT in a page (docs/adr/1599-*.md; scripts/web-test-keyboard.mjs, ask): on a text page and on a 32-bit image, near the last row, and in a program that uses _DISPLAY, which shows no more after it; then INPUT$ on the image and on a text page; each answer is also printed on the console
$CONSOLE
DIM who AS STRING, age AS LONG, k AS STRING, i AS LONG
LOCATE 22, 1
INPUT "Your name"; who
INPUT "Your age"; age
say "text " + who + STR$(age)
SCREEN _NEWIMAGE(640, 400, 32)
LOCATE 22, 1
LINE INPUT "Say something: "; who
say "image " + who
CLS
PRINT "asked";
_DISPLAY
say "displayed"
LOCATE 10, 1
INPUT ; "Once more"; who
LOCATE 12, 1
PRINT "not shown before _DISPLAY"
say "last " + who
DO
    _LIMIT 30
    k = INKEY$
LOOP UNTIL LEN(k)
_DISPLAY
say "key " + k
k = INPUT$(3)
who = "keys"
FOR i = 1 TO 3: who = who + STR$(ASC(k, i)): NEXT
say who
SCREEN 0
_AUTODISPLAY
LOCATE 3, 1
PRINT "Press any key"
k = INPUT$(1)
say "pressed " + k
SYSTEM

SUB say (text AS STRING)
    _DEST _CONSOLE
    PRINT text
    _DEST 0
END SUB
