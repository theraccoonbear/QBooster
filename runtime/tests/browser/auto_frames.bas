' browser: automatic frames (_AUTODISPLAY) of a page that changes only on a key, by its text or by one pixel: at most one every 16 ms, and drawn again only when they differ from what the canvas has (docs/adr/1066-*.md)
$CONSOLE
SCREEN 0
_DEST _CONSOLE: PRINT "ready": _DEST 0
COLOR 14, 1: CLS
LOCATE 2, 2: PRINT "one"
DO
    t# = TIMER
    k$ = INKEY$
    SELECT CASE k$
        CASE "a"
            LOCATE 2, 2: PRINT "two"
            GOSUB done
        CASE "d"
            ' a frame of _DISPLAY, then the page as it was before
            LOCATE 2, 2: PRINT "xxx"
            _DISPLAY
            LOCATE 2, 2: PRINT "two"
            _AUTODISPLAY
            GOSUB done
        CASE "p"
            SCREEN _NEWIMAGE(64, 48, 32)
            GOSUB done
        CASE "l"
            PSET (63, 47), _RGB32(255, 255, 255)
            GOSUB done
        CASE "f"
            PSET (0, 0), _RGB32(255, 255, 255)
            GOSUB done
    END SELECT
LOOP UNTIL k$ = "q"
SYSTEM
done:
_DEST _CONSOLE: PRINT "done "; k$: _DEST 0
RETURN
