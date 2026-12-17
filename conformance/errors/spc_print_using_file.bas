' expect: conformance/errors/spc_print_using_file.bas:4: error: SPC in PRINT USING is not supported yet
$CONSOLE:ONLY
OPEN "x.tmp" FOR OUTPUT AS #1
PRINT #1, USING "##"; SPC(2); 1
SYSTEM
