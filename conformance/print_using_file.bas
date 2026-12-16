' PRINT #n, USING to a file: CRLF line ends, a trailing ; or , (no line end), items before USING, the column after USING for a later , zone, errors (text written before the error, bad file number), read back byte by byte
$CONSOLE:ONLY
ON ERROR GOTO handler
OPEN "pu_file.txt" FOR OUTPUT AS #1
PRINT #1, USING "[##.##]"; 1.5; -2.25
PRINT #1, USING "[&]"; "a";
PRINT #1, USING "[!]"; "bc",
PRINT #1, "x"
PRINT #1, "ab"; USING "[##]"; 5
PRINT #1, "ab", USING "[##]"; 6
PRINT #1, USING "[##]"; 7;
PRINT #1, , "z"
PRINT #1, USING "[##]"; 1; "q"; 2
PRINT #1, "|"
PRINT #1, USING "abc"; 1
PRINT #1, "|"
PRINT #1, USING "[#.#^^^^]"; 2.5#
CLOSE #1
PRINT #7, USING "[##]"; 1
PRINT "|"
t$ = _READFILE$("pu_file.txt")
FOR k = 1 TO LEN(t$)
    c$ = MID$(t$, k, 1)
    SELECT CASE ASC(c$)
        CASE 13: PRINT "<CR>";
        CASE 10: PRINT "<LF>"
        CASE ELSE: PRINT c$;
    END SELECT
NEXT
KILL "pu_file.txt"
PRINT "end"
SYSTEM

handler:
PRINT "err"; ERR;
RESUME NEXT
