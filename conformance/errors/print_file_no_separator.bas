' expect: conformance/errors/print_file_no_separator.bas:4: error: expected ';', ',' or end of PRINT, found '1'
$CONSOLE:ONLY
OPEN "print_file_no_separator.txt" FOR OUTPUT AS #1
PRINT #1, "a"1
CLOSE #1
SYSTEM
