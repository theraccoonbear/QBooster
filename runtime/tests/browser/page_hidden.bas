' browser: the page-hidden signal, the file /tmp/qbrt_hidden, which the page makes while it is hidden and removes when it is visible again; the program, which waits for an animation frame at each _DISPLAY, keeps running while it exists (docs/adr/1511-*.md); natively the file never exists
$CONSOLE
SCREEN _NEWIMAGE(64, 48, 32)
_DEST _CONSOLE
DIM AS INTEGER shown, polls
DIM AS DOUBLE t0
t0 = TIMER
IF _FILEEXISTS("/tmp/qbrt_hidden") THEN PRINT "start: file" ELSE PRINT "start: none"
DO
    IF _FILEEXISTS("/tmp/qbrt_hidden") THEN
        IF shown = 0 THEN
            shown = -1
            PRINT "hidden"
        END IF
        polls = polls + 1
        IF polls = 5 THEN PRINT "stepping while hidden"
    ELSEIF shown THEN
        PRINT "visible"
        EXIT DO
    END IF
    IF TIMER - t0 > 120 THEN
        PRINT "gave up"
        EXIT DO
    END IF
    _DISPLAY
LOOP
SYSTEM
