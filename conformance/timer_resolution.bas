' Probes: TIMER resolution: bare TIMER is a SINGLE in steps of 1/18.2 s, TIMER(acc) is a multiple of acc (.001, .01, .5, 1), values lie in 0..86400 and never decrease within a window (a midnight wrap aside), TIMER(.001) moves in millisecond steps, and an accuracy of 0 or less is error 5. Booleans only, no clock values.
$CONSOLE:ONLY
DIM v AS DOUBLE, p AS DOUBLE, t0 AS DOUBLE, x AS DOUBLE, el AS DOUBLE
DIM bad AS LONG, back AS LONG, steps AS LONG, k AS INTEGER, e AS INTEGER
DIM acc(1 TO 4) AS DOUBLE
ON ERROR GOTO Trap

t0 = TIMER(.001): p = TIMER
DO
    v = TIMER
    x = v * 18.2
    IF ABS(x - INT(x + .5)) > .1 THEN bad = bad + 1
    IF v <> CSNG(v) THEN bad = bad + 1
    IF v < 0 OR v > 86400 THEN bad = bad + 1
    IF v < p AND p - v < 43200 THEN back = back + 1
    IF v <> p THEN steps = steps + 1
    p = v
    el = TIMER(.001) - t0: IF el < 0 THEN el = el + 86400
LOOP UNTIL el >= 1
PRINT "TIMER on 1/18.2 s steps"; bad = 0; "never back"; back = 0; "moved"; steps >= 3

acc(1) = .001: acc(2) = .01: acc(3) = .5: acc(4) = 1
FOR k = 1 TO 4
    bad = 0: back = 0: steps = 0
    t0 = TIMER(.001): p = TIMER(acc(k))
    DO
        v = TIMER(acc(k))
        x = v / acc(k)
        IF ABS(x - INT(x + .5)) > .001 THEN bad = bad + 1
        IF v < 0 OR v > 86400 THEN bad = bad + 1
        IF v < p AND p - v < 43200 THEN back = back + 1
        IF v <> p THEN steps = steps + 1
        p = v
        el = TIMER(.001) - t0: IF el < 0 THEN el = el + 86400
    LOOP UNTIL el >= .5
    PRINT "TIMER("; acc(k); ") multiples"; bad = 0; "never back"; back = 0;
    IF k = 1 THEN PRINT "ms steps"; steps >= 20 ELSE PRINT
NEXT k

e = 0: v = TIMER(0): PRINT "TIMER(0): e ="; e; "v ="; v
e = 0: v = TIMER(-1): PRINT "TIMER(-1): e ="; e; "v ="; v
SYSTEM

Trap:
e = ERR
RESUME NEXT
