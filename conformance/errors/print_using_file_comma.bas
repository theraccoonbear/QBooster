' expect: conformance/errors/print_using_file_comma.bas:4: error: expected ';' after the PRINT USING format, found ','
$CONSOLE:ONLY
OPEN "x" FOR OUTPUT AS #1
PRINT #1, USING "##", 1
