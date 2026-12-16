' INPUT$(n, #f) and INPUT$(n, f) on a file opened FOR BINARY: raw bytes (CR, LF, CHR$(26), CHR$(0)), consecutive reads, n rounded, short reads at the end, EOF
$CONSOLE:ONLY
ON ERROR GOTO bad
_WRITEFILE "idb.bin", "ab" + CHR$(13) + CHR$(10) + "c" + CHR$(10) + CHR$(13) + CHR$(26) + "d" + CHR$(0) + "e"
OPEN "idb.bin" FOR BINARY AS #1
PRINT "lof"; LOF(1); "eof"; EOF(1)
show INPUT$(1, #1)
show INPUT$(2, 1)
f = 1
show INPUT$(3, #f)
show INPUT$(2, f)
PRINT "eof"; EOF(1)
show INPUT$(0, 1)
show INPUT$(0, #1)
show INPUT$(1.5, 1)
PRINT "eof"; EOF(1)
show INPUT$(2.5, #1)
PRINT "eof"; EOF(1)
show INPUT$(3, 1)
PRINT "eof"; EOF(1)
x$ = "X": PUT #1, 3, x$
PRINT "eof"; EOF(1)
show INPUT$(2, #1)
x$ = "Y": PUT #1, 10, x$
show INPUT$(1, 1)
PRINT "eof"; EOF(1)
show INPUT$(1, 1)
PRINT "eof"; EOF(1)
CLOSE #1
OPEN "idb.bin" FOR BINARY AS #2
n% = 4: g& = 2
a$ = INPUT$(n%, #g&) + "|" + INPUT$(n% - 1, g& + 0)
show a$
PRINT INPUT$(2, 2); LEN(INPUT$(100, #2)); EOF(2)
CLOSE #2
OPEN "idb_empty.bin" FOR BINARY AS #3
PRINT "empty lof"; LOF(3); "eof"; EOF(3)
show INPUT$(5, 3)
PRINT "eof"; EOF(3)
CLOSE #3
KILL "idb.bin"
KILL "idb_empty.bin"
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
