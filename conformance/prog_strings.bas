' Program: string processing: word count, Caesar and ROT13, palindromes, reversing words, case counting
' Pending: waits on #3 (FUNCTION), #4 (string library) and #6 (arrays)
$CONSOLE:ONLY
DIM text AS STRING
text = "The quick brown fox jumps over the lazy dog. A man, a plan, a canal: Panama!"
PRINT text
PRINT "length ="; LEN(text)
PRINT "words ="; WordCount%(text)
PRINT "upper: "; UCASE$(text)
PRINT "lower: "; LCASE$(text)
PRINT "reversed: "; Rev$(text)
PRINT "words reversed: "; RevWords$("one two  three four")

DIM enc AS STRING
enc = Caesar$("Hello, World!", 3)
PRINT enc
PRINT Caesar$(enc, -3)
PRINT Caesar$("xyz XYZ", 5)
PRINT Caesar$("Hello, World!", 13)
PRINT Caesar$(Caesar$("Hello, World!", 13), 13)

DIM tests(1 TO 5) AS STRING, i AS INTEGER
tests(1) = "racecar"
tests(2) = "A man, a plan, a canal: Panama"
tests(3) = "hello"
tests(4) = "Was it a car or a cat I saw?"
tests(5) = ""
FOR i = 1 TO 5
    IF IsPal%(tests(i)) THEN
        PRINT CHR$(34); tests(i); CHR$(34); " is a palindrome"
    ELSE
        PRINT CHR$(34); tests(i); CHR$(34); " is not a palindrome"
    END IF
NEXT i

DIM vowels AS INTEGER, upper AS INTEGER, cons AS INTEGER, ch AS STRING
FOR i = 1 TO LEN(text)
    ch = MID$(text, i, 1)
    IF INSTR("AEIOUaeiou", ch) > 0 THEN
        vowels = vowels + 1
    ELSEIF (ch >= "A" AND ch <= "Z") OR (ch >= "a" AND ch <= "z") THEN
        cons = cons + 1
    END IF
    IF ch >= "A" AND ch <= "Z" THEN upper = upper + 1
NEXT i
PRINT "vowels="; vowels; "consonants="; cons; "uppercase="; upper
PRINT "first 'the' at"; INSTR(text, "the"); "; case-insensitive"; INSTR(LCASE$(text), "the")
PRINT "[" + LTRIM$("   padded  ") + "]"; "[" + RTRIM$("   padded  ") + "]"
PRINT LEFT$(text, 9); "|"; RIGHT$(text, 7); "|"; MID$(text, 5, 5)
PRINT ASC("A"); ASC("z"); CHR$(72) + CHR$(105)
PRINT STRING$(5, "-"); SPACE$(3); "|"
SYSTEM

FUNCTION WordCount% (s AS STRING)
    DIM i AS INTEGER, inWord AS INTEGER, n AS INTEGER, c AS STRING
    FOR i = 1 TO LEN(s)
        c = MID$(s, i, 1)
        IF (c >= "A" AND c <= "Z") OR (c >= "a" AND c <= "z") THEN
            IF NOT inWord THEN n = n + 1: inWord = -1
        ELSE
            inWord = 0
        END IF
    NEXT i
    WordCount% = n
END FUNCTION

FUNCTION Rev$ (s AS STRING)
    DIM i AS INTEGER, r AS STRING
    FOR i = LEN(s) TO 1 STEP -1
        r = r + MID$(s, i, 1)
    NEXT i
    Rev$ = r
END FUNCTION

FUNCTION RevWords$ (s AS STRING)
    DIM i AS INTEGER, w AS STRING, r AS STRING, c AS STRING
    FOR i = 1 TO LEN(s) + 1
        IF i <= LEN(s) THEN c = MID$(s, i, 1) ELSE c = " "
        IF c = " " THEN
            IF LEN(w) > 0 THEN
                IF LEN(r) > 0 THEN r = w + " " + r ELSE r = w
                w = ""
            END IF
        ELSE
            w = w + c
        END IF
    NEXT i
    RevWords$ = r
END FUNCTION

FUNCTION Caesar$ (s AS STRING, shift AS INTEGER)
    DIM i AS INTEGER, c AS INTEGER, r AS STRING
    FOR i = 1 TO LEN(s)
        c = ASC(MID$(s, i, 1))
        IF c >= 65 AND c <= 90 THEN
            c = 65 + ((c - 65 + shift + 26) MOD 26)
        ELSEIF c >= 97 AND c <= 122 THEN
            c = 97 + ((c - 97 + shift + 26) MOD 26)
        END IF
        r = r + CHR$(c)
    NEXT i
    Caesar$ = r
END FUNCTION

FUNCTION IsPal% (s AS STRING)
    DIM i AS INTEGER, c AS STRING, t AS STRING
    FOR i = 1 TO LEN(s)
        c = UCASE$(MID$(s, i, 1))
        IF (c >= "A" AND c <= "Z") THEN t = t + c
    NEXT i
    IsPal% = (t = Rev$(t))
END FUNCTION
