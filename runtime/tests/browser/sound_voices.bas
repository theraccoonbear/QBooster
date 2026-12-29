' browser: the voices of SOUND and PLAY while the program computes, many short sounds, and silence after the end (docs/adr/1622-*.md)
$CONSOLE:ONLY
DEFLNG A-Z
Await "/tmp/go"
' two voices that start together, left and right
SOUND WAIT
SOUND 440, 4, , -1, , , 0
SOUND 440, 4, , 1, , , 1 RESUME
Await "/tmp/go2"
' a tune on the left, where voice 0 still is, and a second voice on the right while it plays; the program only computes
PLAY "MBT120L4CDEF"
Compute
SOUND 880, 9.1, , 1, , , 2
Compute
PRINT "computed"
Await "/tmp/go3"
FOR v = 0 TO 3: SOUND 200, .2, .1, , , , v: NEXT
FOR i = 1 TO 4000: PLAY "MB", "MB", "MB", "MB": SOUND 200 + i MOD 50, .2, .1, , , , i MOD 4: NEXT
PRINT "many"
Await "/tmp/go4"
SYSTEM

SUB Await (f AS STRING)
    DO UNTIL _FILEEXISTS(f): _LIMIT 100: LOOP
END SUB

' looks at nothing outside, so the page gets no turn
SUB Compute
    FOR i = 1 TO 60000000: x = x + i: IF x > 1000000 THEN x = 0
    NEXT
    IF x < 0 THEN PRINT x
END SUB
