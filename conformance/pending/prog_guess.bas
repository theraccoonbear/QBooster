' Program: number-guessing game: a binary-search bot plays against a seeded RNG for 25 rounds (RANDOMIZE, RND, SUB, loops)
' Pending: waits on #3 (FUNCTION, CONST), #4 (RANDOMIZE/RND) and #6 (arrays)
$CONSOLE:ONLY
CONST ROUNDS = 25, TOP = 1000
DIM r AS INTEGER, secret AS INTEGER, tries AS INTEGER
DIM totalTries AS LONG, worst AS INTEGER, best AS INTEGER
DIM hist(0 TO 12) AS INTEGER, i AS INTEGER

RANDOMIZE 7
best = 99
FOR r = 1 TO ROUNDS
    secret = INT(RND * TOP) + 1
    tries = PlayRound%(secret, r <= 2)
    PRINT "round"; r; "secret"; secret; "tries"; tries
    totalTries = totalTries + tries
    IF tries > worst THEN worst = tries
    IF tries < best THEN best = tries
    hist(tries) = hist(tries) + 1
NEXT r
PRINT "total tries ="; totalTries
PRINT "average ="; totalTries / ROUNDS
PRINT "best ="; best; "worst ="; worst
FOR i = 1 TO 12
    IF hist(i) > 0 THEN PRINT i; hist(i); STRING$(hist(i), "#")
NEXT i
SYSTEM

FUNCTION PlayRound% (secret AS INTEGER, verbose AS INTEGER)
    DIM lo AS INTEGER, hi AS INTEGER, g AS INTEGER, n AS INTEGER
    lo = 1: hi = TOP
    DO
        g = (lo + hi) \ 2
        n = n + 1
        IF verbose THEN PRINT "  guess"; g;
        IF g = secret THEN
            IF verbose THEN PRINT "correct"
            EXIT DO
        ELSEIF g < secret THEN
            IF verbose THEN PRINT "too low"
            lo = g + 1
        ELSE
            IF verbose THEN PRINT "too high"
            hi = g - 1
        END IF
    LOOP
    PlayRound% = n
END FUNCTION
