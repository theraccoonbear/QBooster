' Local string arrays larger than the runtime's pool of released strings, made and freed again and again: every element starts empty, whatever was in the one before; = and <> of strings that differ only in length or in their last byte
$CONSOLE:ONLY
DEFLNG A-Z
DIM SHARED held(6000) AS STRING

PRINT Work(100, 1); Work(4095, 2); Work(4096, 3); Work(4097, 4); Work(9000, 5); Work(100, 6)
PRINT Nested(3)

' strings kept while others come and go
FOR i = 0 TO 6000: held(i) = MKL$(i): NEXT
PRINT Work(9000, 7)
bad = 0
FOR i = 0 TO 6000: IF CVL(held(i)) <> i THEN bad = bad + 1
NEXT
PRINT bad
REDIM grow(10) AS STRING
grow(3) = "three": grow(10) = STRING$(100, "x")
FOR n = 1000 TO 9000 STEP 4000
    REDIM _PRESERVE grow(n) AS STRING
    grow(n) = "end" + STR$(n)
    filled = 0
    FOR i = 0 TO n: IF LEN(grow(i)) THEN filled = filled + 1
    NEXT
    PRINT n; filled; grow(3); LEN(grow(10)); grow(n)
NEXT

RESTORE pairs
DO
    READ a$, b$
    IF a$ = "." THEN EXIT DO
    PRINT "["; a$; "] ["; b$; "]"; a$ = b$; a$ <> b$; b$ = a$; b$ <> a$; a$ < b$; a$ > b$
LOOP
z$ = "ab" + CHR$(0)
PRINT z$ = "ab"; z$ <> "ab"; z$ = "ab" + CHR$(0); z$ = "ab" + CHR$(1); z$ <> "ab" + CHR$(1); LEFT$(z$, 2) = "ab"
l$ = STRING$(5000, "l")
PRINT l$ = l$ + ""; l$ = l$ + "l"; l$ <> LEFT$(l$, 4999); l$ = LEFT$(l$, 4999) + "m"; l$ = LEFT$(l$, 4999) + "l"
SYSTEM

pairs:
DATA "","","","a","a","a","a","b","ab","a","abc","abd","abc","abcd","long enough to need more than one word","long enough to need more than one word"
DATA ".","."

FUNCTION Work (n, seed)
    DIM part(n) AS STRING
    FOR i = 0 TO n
        IF LEN(part(i)) OR part(i) <> "" THEN dirty = dirty + 1
        IF (i + seed) MOD 3 = 0 THEN part(i) = STRING$(i MOD 90, 65 + seed) ELSE part(i) = MKI$(i MOD 30000)
    NEXT
    FOR i = 0 TO n: total = total + LEN(part(i)): NEXT
    PRINT "Work"; n; dirty; total
    Work = total
END FUNCTION

FUNCTION Nested (depth)
    DIM part(2000) AS STRING
    FOR i = 0 TO 2000
        IF LEN(part(i)) THEN dirty = dirty + 1
        part(i) = CHR$(65 + depth) + STR$(i)
    NEXT
    IF depth THEN below = Nested(depth - 1)
    FOR i = 0 TO 2000
        IF part(i) <> CHR$(65 + depth) + STR$(i) THEN dirty = dirty + 1
    NEXT
    PRINT "Nested"; depth; dirty
    Nested = below + 1
END FUNCTION
