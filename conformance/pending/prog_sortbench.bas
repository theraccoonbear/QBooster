' Program: sort benchmark on 2000 pseudo-random numbers, printing only checksums (RANDOMIZE with fixed seed, RND, shell sort, quicksort, counting sort)
' Pending: waits on #3, #4 (RANDOMIZE/RND) and #6 (arrays)
$CONSOLE:ONLY
CONST N = 2000
DIM src(1 TO N) AS LONG
DIM a(1 TO N) AS LONG
DIM i AS INTEGER, chk AS LONG, k AS LONG
DIM SHARED cmpCount AS LONG

RANDOMIZE 42
FOR i = 1 TO N
    src(i) = INT(RND * 10000)
NEXT i
PRINT "source check ="; Checksum&(src(), N); "first"; src(1); src(2); src(3)

Reload src(), a(), N
cmpCount = 0
ShellSort a(), N
PRINT "shell     "; Checksum&(a(), N); cmpCount; IsSorted%(a(), N)

Reload src(), a(), N
cmpCount = 0
Quick a(), 1, N
PRINT "quick     "; Checksum&(a(), N); cmpCount; IsSorted%(a(), N)

DIM cnt(0 TO 9999) AS INTEGER, j AS INTEGER, outPos AS INTEGER
FOR i = 1 TO N
    cnt(src(i)) = cnt(src(i)) + 1
NEXT i
outPos = 0
FOR k = 0 TO 9999
    FOR j = 1 TO cnt(k)
        outPos = outPos + 1
        a(outPos) = k
    NEXT j
NEXT k
PRINT "counting  "; Checksum&(a(), N); IsSorted%(a(), N)
PRINT "min"; a(1); "median"; a(N \ 2); "max"; a(N)
k = 0
FOR i = 1 TO N
    k = k + a(i)
NEXT i
PRINT "sum"; k; "mean"; k / N
SYSTEM

SUB Reload (s() AS LONG, d() AS LONG, n AS INTEGER)
    DIM i AS INTEGER
    FOR i = 1 TO n
        d(i) = s(i)
    NEXT i
END SUB

SUB ShellSort (a() AS LONG, n AS INTEGER)
    DIM gap AS INTEGER, i AS INTEGER, j AS INTEGER, v AS LONG
    gap = n \ 2
    DO WHILE gap > 0
        FOR i = gap + 1 TO n
            v = a(i)
            j = i
            DO WHILE j > gap
                cmpCount = cmpCount + 1
                IF a(j - gap) <= v THEN EXIT DO
                a(j) = a(j - gap)
                j = j - gap
            LOOP
            a(j) = v
        NEXT i
        gap = gap \ 2
    LOOP
END SUB

SUB Quick (a() AS LONG, lo AS INTEGER, hi AS INTEGER)
    DIM i AS INTEGER, j AS INTEGER, p AS LONG, t AS LONG
    IF lo >= hi THEN EXIT SUB
    p = a((lo + hi) \ 2)
    i = lo: j = hi
    DO
        DO WHILE a(i) < p
            i = i + 1: cmpCount = cmpCount + 1
        LOOP
        DO WHILE a(j) > p
            j = j - 1: cmpCount = cmpCount + 1
        LOOP
        IF i <= j THEN
            t = a(i): a(i) = a(j): a(j) = t
            i = i + 1: j = j - 1
        END IF
    LOOP WHILE i <= j
    Quick a(), lo, j
    Quick a(), i, hi
END SUB

FUNCTION Checksum& (a() AS LONG, n AS INTEGER)
    DIM i AS INTEGER, s AS LONG
    FOR i = 1 TO n
        s = (s * 31 + a(i)) MOD 1000003
    NEXT i
    Checksum& = s
END FUNCTION

FUNCTION IsSorted% (a() AS LONG, n AS INTEGER)
    DIM i AS INTEGER
    IsSorted% = -1
    FOR i = 1 TO n - 1
        IF a(i) > a(i + 1) THEN IsSorted% = 0: EXIT FUNCTION
    NEXT i
END FUNCTION
