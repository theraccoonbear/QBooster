' Program: prime sieve with a flag array, twin primes, prime gaps and a summary table
' Pending: waits on #3 (CONST, DIM) and #6 (arrays)
$CONSOLE:ONLY
CONST LIMIT = 500
DIM isComposite(LIMIT) AS INTEGER
DIM i AS INTEGER, j AS INTEGER, count AS INTEGER
DIM prev AS INTEGER, gap AS INTEGER, maxGap AS INTEGER, maxGapAt AS INTEGER
DIM twins AS INTEGER, total AS LONG

FOR i = 2 TO LIMIT
    IF isComposite(i) = 0 THEN
        FOR j = i * i TO LIMIT STEP i
            isComposite(j) = -1
        NEXT j
    END IF
NEXT i

PRINT "Primes up to"; LIMIT
prev = 0
FOR i = 2 TO LIMIT
    IF isComposite(i) = 0 THEN
        count = count + 1
        total = total + i
        PRINT i;
        IF count MOD 10 = 0 THEN PRINT
        IF prev > 0 THEN
            gap = i - prev
            IF gap > maxGap THEN maxGap = gap: maxGapAt = prev
            IF gap = 2 THEN twins = twins + 1
        END IF
        prev = i
    END IF
NEXT i
PRINT
PRINT "count ="; count
PRINT "sum ="; total
PRINT "twin pairs ="; twins
PRINT "largest gap ="; maxGap; "after"; maxGapAt
PRINT "average ="; total / count

PRINT "Primes by decade:"
DIM d AS INTEGER, c AS INTEGER
FOR d = 0 TO 4
    c = 0
    FOR i = d * 100 + 1 TO d * 100 + 100
        IF i >= 2 THEN
            IF isComposite(i) = 0 THEN c = c + 1
        END IF
    NEXT i
    PRINT d * 100 + 1; "-"; d * 100 + 100; ":"; c; STRING$(c \ 2, "*")
NEXT d
SYSTEM
