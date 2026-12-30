' browser: the voices of SOUND and PLAY while the program computes, raw samples, many short sounds, and silence after the end (docs/adr/1622-*.md)
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED steps
steps = 60000000
Await "/tmp/go"
' two voices that start together, left and right, 20 times
FOR k = 1 TO 20
    SOUND WAIT
    SOUND 440, 2, , -1, , , 0
    SOUND 440, 2, , 1, , , 1 RESUME
    _DELAY .2
NEXT
PRINT "together"
Await "/tmp/go2"
' a tune on the left, where voice 0 still is, and a second voice on the right while it plays; the program only computes.
' How long that takes depends on the machine: when the tune was nearly over by then, once more with fewer steps
DO
    PLAY "MBT120L4CDEF"
    Compute
    IF PLAY(0) > .8 THEN EXIT DO
    Fewer
LOOP
SOUND 880, 9.1, , 1, , , 2
Compute
PRINT "computed"
Await "/tmp/go5"
' one voice, silent for a while and then two notes, the second while the first plays; once more when that was over by then
DO
    SOUND 440, 2, 0, 1, , , 2
    FOR k = 1 TO 6: Compute: NEXT
    SOUND 440, 9.1, 1, 1, , , 2
    Compute
    IF PLAY(2) > .05 THEN EXIT DO
    Fewer
LOOP
SOUND 660, 9.1, 1, 1, , , 2
PRINT "followed"
Await "/tmp/go6"
' a block of raw samples from silence, and how many are left at once
FOR i = 1 TO 1024: _SNDRAW 1: NEXT
n = _SNDRAWLEN * _SNDRATE
PRINT "left"; n
Await "/tmp/go7"
' the same from silence, in eight blocks
FOR i = 1 TO 8192: _SNDRAW 1: NEXT
PRINT "raw"
Await "/tmp/go3"
FOR v = 0 TO 3: SOUND 200, .2, .1, , , , v: NEXT
FOR i = 1 TO 4000: PLAY "MB", "MB", "MB", "MB": SOUND 200 + i MOD 50, .2, .1, , , , i MOD 4: NEXT
PRINT "many"
Await "/tmp/go4"
SYSTEM

SUB Await (f AS STRING)
    DO UNTIL _FILEEXISTS(f): _LIMIT 100: LOOP
END SUB

' a second of silence, by which the page knows the last try from the ones before
SUB Fewer
    steps = steps \ 2
    DO WHILE PLAY(0) + PLAY(2) > 0: _LIMIT 100: LOOP
    _DELAY 1
END SUB

' looks at nothing outside, so the page gets no turn
SUB Compute
    FOR i = 1 TO steps: x = x + i: IF x > 1000000 THEN x = 0
    NEXT
    IF x < 0 THEN PRINT x
END SUB
