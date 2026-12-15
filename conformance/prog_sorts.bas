' Program: bubble, insertion and selection sort on the same data, with comparison and swap counts and a checksum
' Pending: waits on #3 (SUB/FUNCTION, CONST) and #6 (arrays)
$CONSOLE:ONLY
CONST N = 40
DIM src(1 TO N) AS INTEGER
DIM a(1 TO N) AS INTEGER
DIM i AS INTEGER, seed AS LONG
DIM cmp AS LONG, swp AS LONG

seed = 12345
FOR i = 1 TO N
    seed = (seed * 1103 + 12345) MOD 32749
    src(i) = seed MOD 100
NEXT i

PRINT "input:"
CALL Show(src(), N)

Reload src(), a(), N
cmp = 0: swp = 0
BubbleSort a(), N, cmp, swp
PRINT "bubble:   cmp="; cmp; "swaps="; swp; "check="; Checksum&(a(), N); "sorted="; IsSorted%(a(), N)

Reload src(), a(), N
cmp = 0: swp = 0
InsertionSort a(), N, cmp, swp
PRINT "insertion: cmp="; cmp; "swaps="; swp; "check="; Checksum&(a(), N); "sorted="; IsSorted%(a(), N)

Reload src(), a(), N
cmp = 0: swp = 0
SelectionSort a(), N, cmp, swp
PRINT "selection: cmp="; cmp; "swaps="; swp; "check="; Checksum&(a(), N); "sorted="; IsSorted%(a(), N)

PRINT "output:"
CALL Show(a(), N)
PRINT "unsorted check="; Checksum&(src(), N); "sorted="; IsSorted%(src(), N)
SYSTEM

SUB Reload (s() AS INTEGER, d() AS INTEGER, n AS INTEGER)
    DIM i AS INTEGER
    FOR i = 1 TO n
        d(i) = s(i)
    NEXT i
END SUB

SUB Show (a() AS INTEGER, n AS INTEGER)
    DIM i AS INTEGER
    FOR i = 1 TO n
        PRINT a(i);
        IF i MOD 10 = 0 THEN PRINT
    NEXT i
END SUB

SUB BubbleSort (a() AS INTEGER, n AS INTEGER, cmp AS LONG, swp AS LONG)
    DIM i AS INTEGER, j AS INTEGER, t AS INTEGER, swapped AS INTEGER
    FOR i = 1 TO n - 1
        swapped = 0
        FOR j = 1 TO n - i
            cmp = cmp + 1
            IF a(j) > a(j + 1) THEN
                t = a(j): a(j) = a(j + 1): a(j + 1) = t
                swp = swp + 1
                swapped = -1
            END IF
        NEXT j
        IF NOT swapped THEN EXIT FOR
    NEXT i
END SUB

SUB InsertionSort (a() AS INTEGER, n AS INTEGER, cmp AS LONG, swp AS LONG)
    DIM i AS INTEGER, j AS INTEGER, v AS INTEGER
    FOR i = 2 TO n
        v = a(i)
        j = i - 1
        DO WHILE j >= 1
            cmp = cmp + 1
            IF a(j) <= v THEN EXIT DO
            a(j + 1) = a(j)
            swp = swp + 1
            j = j - 1
        LOOP
        a(j + 1) = v
    NEXT i
END SUB

SUB SelectionSort (a() AS INTEGER, n AS INTEGER, cmp AS LONG, swp AS LONG)
    DIM i AS INTEGER, j AS INTEGER, m AS INTEGER, t AS INTEGER
    FOR i = 1 TO n - 1
        m = i
        FOR j = i + 1 TO n
            cmp = cmp + 1
            IF a(j) < a(m) THEN m = j
        NEXT j
        IF m <> i THEN
            t = a(i): a(i) = a(m): a(m) = t
            swp = swp + 1
        END IF
    NEXT i
END SUB

FUNCTION Checksum& (a() AS INTEGER, n AS INTEGER)
    DIM i AS INTEGER, s AS LONG
    FOR i = 1 TO n
        s = (s * 31 + a(i)) MOD 1000003
    NEXT i
    Checksum& = s
END FUNCTION

FUNCTION IsSorted% (a() AS INTEGER, n AS INTEGER)
    DIM i AS INTEGER
    IsSorted% = -1
    FOR i = 1 TO n - 1
        IF a(i) > a(i + 1) THEN IsSorted% = 0: EXIT FUNCTION
    NEXT i
END FUNCTION
