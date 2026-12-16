' INPUT$(n, #f) and INPUT$(n, f) on a file opened FOR INPUT: raw CR/LF bytes, consecutive reads, CHR$(26) as the end, EOF after an exact read, error 62 past the end, mixed with LINE INPUT # and INPUT #
$CONSOLE:ONLY
ON ERROR GOTO bad
_WRITEFILE "idt.txt", "ab" + CHR$(13) + CHR$(10) + "c" + CHR$(10) + CHR$(13) + CHR$(0) + CHR$(26) + "d"
OPEN "idt.txt" FOR INPUT AS #1
PRINT "lof"; LOF(1); "eof"; EOF(1)
show INPUT$(1, #1)
show INPUT$(2, 1)
f = 1
show INPUT$(3, #f)
PRINT "eof"; EOF(1)
show INPUT$(1.5, f)
PRINT "eof"; EOF(1)
show INPUT$(0, 1)
PRINT "past chr 26"
c$ = INPUT$(1, 1)
PRINT LEN(c$); EOF(1)
CLOSE #1

_WRITEFILE "idt.txt", "abc"
OPEN "idt.txt" FOR INPUT AS #1
show INPUT$(3, 1)
PRINT "eof"; EOF(1)
show INPUT$(0, #1)
PRINT "past end"
c$ = INPUT$(1, #1)
PRINT LEN(c$); EOF(1)
CLOSE #1

OPEN "idt.txt" FOR INPUT AS #1
PRINT "short read"
c$ = INPUT$(5, 1)
PRINT LEN(c$); EOF(1); LEFT$(c$, 3)
CLOSE #1

_WRITEFILE "idt.txt", "abcd"
OPEN "idt.txt" FOR INPUT AS #1
show INPUT$(2, 1)
PRINT "eof"; EOF(1)
show INPUT$(1, 1)
PRINT "eof"; EOF(1)
show INPUT$(1, 1)
PRINT "eof"; EOF(1)
CLOSE #1

_WRITEFILE "idt.txt", CHR$(26) + "x"
OPEN "idt.txt" FOR INPUT AS #1
PRINT "leading chr 26"; EOF(1)
c$ = INPUT$(1, 1)
PRINT LEN(c$); EOF(1)
CLOSE #1

_WRITEFILE "idt.txt", ""
OPEN "idt.txt" FOR INPUT AS #1
PRINT "empty"; EOF(1)
show INPUT$(0, 1)
c$ = INPUT$(2, 1)
PRINT LEN(c$); EOF(1)
CLOSE #1

_WRITEFILE "idt.txt", "l1" + CHR$(13) + CHR$(10) + "l2" + CHR$(10) + "7,8" + CHR$(13) + CHR$(10) + "z"
OPEN "idt.txt" FOR INPUT AS #1
LINE INPUT #1, l$
PRINT l$
show INPUT$(2, #1)
LINE INPUT #1, l$
PRINT "["; l$; "]"
INPUT #1, v
PRINT v
show INPUT$(2, 1)
LINE INPUT #1, l$
PRINT "["; l$; "]"; EOF(1)
CLOSE #1

KILL "idt.txt"
PRINT "end"
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT

SUB show (s$)
    PRINT LEN(s$); ":";
    FOR i = 1 TO LEN(s$)
        PRINT " "; HEX$(ASC(s$, i));
    NEXT
    PRINT
END SUB
