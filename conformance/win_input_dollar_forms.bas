' INPUT$(n) from the keyboard, n: 0 waits for nothing, a fraction is rounded as for a LONG, a variable and an expression; below 0 is error 52; after an error in the same statement no key is taken; two in one expression; in PRINT, IF, a SUB's argument, a FUNCTION and a fixed-length string; beside INPUT$ of a file; input typed into the window (docs/adr/1599-*.md)
' window
$CONSOLE
'> wait ready
'> tap a
'> tap b
'> tap c
'> tap d
'> tap e
'> tap f
'> tap g
'> tap h
'> tap i
'> tap j
'> tap k
'> tap l
'> tap m
'> tap n
'> tap o
'> tap p
'> wait two
'> tap q
'> tap r
'> tap s
'> tap t
'> tap u
'> tap v
'> tap w
'> tap x
'> tap y
'> tap z
'> tap 1
'> tap 2
'> tap 3
'> tap 4
'> tap 5
'> tap 6
'> tap 7
'> tap 8
'> tap 9
'> tap 0
DIM SHARED s AS STRING
DIM a AS STRING, n AS INTEGER, d AS DOUBLE, f AS STRING * 4, t AS STRING
ON ERROR GOTO bad
SCREEN 0
Show "zero", INPUT$(0)
OPEN "ready" FOR OUTPUT AS #1: CLOSE #1
Show "2.5", INPUT$(2.5)
Show "1.5", INPUT$(1.5)
Show ".5", INPUT$(.5)
d = 1.2: Show "1.2", INPUT$(d)
n = 2: Show "n", INPUT$(n)
Show "n + 1", INPUT$(n + 1)
a = "kept": a = INPUT$(-1): Show "-1", a
a = "kept": a = INPUT$(1) + INPUT$(-1): Show "1 + -1", a
a = "kept": a = INPUT$(-1) + INPUT$(1): Show "-1 + 1", a
a = INPUT$(1) + INPUT$(1): Show "1 + 1", a
a = INPUT$(1) + "-" + INPUT$(2): Show "1 - 2", a
OPEN "two" FOR OUTPUT AS #1: CLOSE #1
IF INPUT$(1) = "q" THEN Show "if", "q" ELSE Show "if", "other"
Show "function", Two$
f = INPUT$(1): Show "fixed", f
MID$(a, 2, 1) = INPUT$(1): Show "mid$", a
SELECT CASE INPUT$(1)
    CASE "v": Show "case", "v"
    CASE ELSE: Show "case", "else"
END SELECT
OPEN "file" FOR OUTPUT AS #1: PRINT #1, "FILE": CLOSE #1
OPEN "file" FOR INPUT AS #1
t = INPUT$(1, #1): Show "file", t + INPUT$(1) + INPUT$(2, 1)
CLOSE #1
KILL "file"
PRINT INPUT$(2); "/"; INPUT$(1); VAL(INPUT$(3)) + 1
Show "printed", CHR$(SCREEN(1, 1)) + CHR$(SCREEN(1, 2)) + CHR$(SCREEN(1, 3)) + CHR$(SCREEN(1, 4)) + CHR$(SCREEN(1, 6)) + CHR$(SCREEN(1, 7)) + CHR$(SCREEN(1, 8))
DO: a = INPUT$(1): t = t + a: LOOP UNTIL a = "7"
Show "loop", t
_DEST _CONSOLE
Show "dest", INPUT$(1)
PRINT s
SYSTEM
bad:
s = s + "error" + STR$(ERR) + CHR$(10)
RESUME NEXT

SUB Show (what AS STRING, t AS STRING)
    s = s + what + " [" + t + "]" + CHR$(10)
END SUB

FUNCTION Two$
    Two$ = INPUT$(2)
END FUNCTION
