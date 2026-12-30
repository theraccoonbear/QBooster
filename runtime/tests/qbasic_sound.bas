' browser: SOUND and PLAY after MB with qbooster --qbasic-sound: the pace of two loops as it was measured with a DOS build (docs/adr/1914-*.md); run by scripts/headless-output-test.sh and scripts/web-test.sh
$CONSOLE:ONLY
DEFINT A-Z
DIM SHARED t0 AS DOUBLE, at(50) AS DOUBLE, tune AS STRING
mode$ = COMMAND$ + ENVIRON$("QBASIC_SOUND_TEST")
IF mode$ = "wait" THEN
    DO UNTIL _FILEEXISTS("/tmp/go"): _DELAY .05: LOOP
END IF
tune = "L10 > CC D E C E L5 D L10 CC DE L5 C < B > L10 CC D E F E D C < B G A B L5 >C C"

' a full queue has 39 entries, the first of them sounding; one more waits until the second sounds
PLAY "MB"
Begin
SOUND 32000, 7.28
FOR i = 2 TO 40
    SOUND 32000, .5
    at(i) = Since#
NEXT
PRINT "39 fit:"; at(39) < .3
PRINT "one more waits for the first to end:"; at(40) > .35 AND at(40) < .9
IF mode$ = "short" THEN PLAY "O2X" + VARPTR$(tune): SYSTEM
Drain

' the notes of a string with an error, 60 of them, are dropped with their entries, whether SOUND WAIT collects or not
ON ERROR GOTO Bad
bad$ = STRING$(60, "C") + "Z"
PLAY "MB"
PLAY bad$
Begin
SOUND 32000, .5
PRINT "after an error the queue is empty:"; Since# < .2
SOUND WAIT
SOUND 32000, .5
PLAY bad$
SOUND RESUME
SOUND 32000, .5
PRINT "and with SOUND WAIT:"; Since# < .3
Drain
PRINT "ready"

' a tune of 27 notes, 54 entries, and 50 waits: of a tick in the title, of .75 ticks in YOU WON
Pace "title", 1
Pace "YOU WON", .75

' MF takes effect while the queue still has 1.5 s
PLAY "MF"
Begin
SOUND 32000, 1
PRINT "after MF a SOUND waits for the queue:"; Since# > 1
SYSTEM

Bad:
RESUME NEXT

' s from the start of the tune at which PLAY and each SOUND returned, read from a video of the DOS build
DATA 1.815,1.829,2.029,2.029,2.228,2.228,2.442,2.442,2.828,2.87,3.227,3.284,3.47
DATA 3.47,3.669,3.669,3.883,3.883,4.083,4.083,4.283,4.297,4.497,4.511,4.697,4.711
DATA 4.911,4.911,5.11,5.11,5.325,5.325,5.524,5.539,5.738,5.738,6.124,6.166,6.537
DATA 6.58,6.637,6.694,6.751,6.808,6.865,6.923,6.98,7.037,7.094,7.151,7.208
DATA 1.847,1.875,2.047,2.061,2.261,2.261,2.46,2.475,2.846,2.903,3.259,3.316,3.488
DATA 3.502,3.702,3.702,3.901,3.916,4.115,4.115,4.315,4.33,4.529,4.529,4.729,4.729
DATA 4.943,4.943,5.143,5.143,5.343,5.357,5.557,5.571,5.756,5.771,6.142,6.199,6.555
DATA 6.612,6.655,6.698,6.741,6.784,6.826,6.869,6.912,6.955,6.998,7.04,7.083

SUB Drain
    DO WHILE PLAY(0) > 0: _DELAY .01: LOOP
END SUB

SUB Begin
    t0 = TIMER(.001)
END SUB

FUNCTION Since#
    s# = TIMER(.001) - t0
    IF s# < -43200 THEN s# = s# + 86400
    Since# = s#
END FUNCTION

' Two judgements. By the program's own queue, whatever the machine's delays: when PLAY or a SOUND returns, 38 entries
' at most wait, and at times 38 do; so neither 37 nor 39 will do. By the clock: no step comes before the measured one,
' which is within .04 s of a queue of 38 and .35 s from one of 39, at some of them; a machine that is held up makes
' steps late. The notes and ticks of the DOS build are 3 % longer than those of qb64pe, which stay as they are here.
SUB Pace (t AS STRING, ticks AS SINGLE)
    DIM m AS DOUBLE, d AS DOUBLE, ends AS DOUBLE, starts(104) AS DOUBLE, left(50) AS DOUBLE
    ' the entries of the tune, a sound and a rest for each note, tenths and fifths of a whole note of 2 s
    lengths$ = "111111211112211111111111222"
    FOR i = 1 TO 27
        d = .2 * VAL(MID$(lengths$, i, 1))
        starts(2 * i - 1) = ends: starts(2 * i) = ends + d * 7 / 8
        ends = ends + d
    NEXT
    FOR i = 1 TO 50: starts(54 + i) = ends + (i - 1) * ticks / 18.2: NEXT
    Drain
    PLAY "MB"
    Begin
    PLAY "O2X" + VARPTR$(tune)
    at(0) = Since#: left(0) = PLAY(0)
    FOR i = 1 TO 50
        SOUND 32000, ticks
        at(i) = Since#: left(i) = PLAY(0)
    NEXT
    early = 0: late = 0: most = 0
    FOR i = 0 TO 50
        READ m
        d = at(i) * 1.03 - m
        IF d < -.1 THEN early = early + 1
        IF d > 1 THEN late = late + 1
        d = ends + i * ticks / 18.2 - left(i) + .01
        waits = 0
        FOR k = 1 TO 54 + i
            IF starts(k) > d THEN waits = waits + 1
        NEXT
        IF waits > most THEN most = waits
    NEXT
    PRINT t; ": steps too early:"; early; " a second late:"; late; " most entries that waited:"; most
    IF early > 0 OR late > 0 OR most <> 38 THEN
        FOR i = 0 TO 50: PRINT at(i);: NEXT
        PRINT
    END IF
END SUB
