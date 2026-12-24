' ? as PRINT at the start of a statement and after THEN, ELSE and a colon: every PRINT form
$CONSOLE:ONLY
DIM i AS LONG, f AS LONG
? "a"; 1
?
? "b", "c"
? 1; 2; -3
? USING "##.#"; 3.14159; 2.5
? "x";
? "y"
? TAB(5); "t"; SPC(3); "s"
IF 1 THEN ? "then"
IF 0 THEN ? "no" ELSE ? "else"
IF 1 THEN ? "p1": ? "p2"
i = 3: ? i: ? i * 2
FOR i = 1 TO 2: ? i;: NEXT
?
f = FREEFILE
OPEN "question.tmp" FOR OUTPUT AS #f
?#f, "to file"; 7
? #f, USING "#.#"; 1.25
CLOSE #f
OPEN "question.tmp" FOR INPUT AS #f
LINE INPUT #f, a$
? a$
LINE INPUT #f, a$
? a$
CLOSE #f
KILL "question.tmp"
? "quote ? mark"
? CHR$(63)
SYSTEM
