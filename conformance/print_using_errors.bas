' PRINT USING runtime errors under ON ERROR: a format with no field (5), a number for a string field and a string for a numeric field (13), INF and NaN (5), an error in an item or the format, the text written before each error and no newline after it
$CONSOLE:ONLY
ON ERROR GOTO handler
PRINT USING "abc"; 5
PRINT "|"
PRINT USING "[+]"; 5
PRINT "|"
PRINT USING "[.^^^^]"; 5
PRINT "|"
PRINT USING "x_"; 5
PRINT "|"
PRINT USING "[&]"; 5
PRINT "|"
PRINT USING "[##]"; "a"
PRINT "|"
PRINT USING "[##][##]"; 1; "a"; 3
PRINT "|"
PRINT USING "[&][&]"; "a"; 2
PRINT "|"
PRINT USING "abc"; "x"
PRINT "|"
d# = 1D+300: d# = d# * d#
PRINT USING "[##.##]"; d#
PRINT "|"
PRINT USING "[##][##.##]"; 1; -d#
PRINT "|"
s! = 1E+30: s! = s! * s!
PRINT USING "[#.##^^^^]"; s!
PRINT "|"
n# = d# - d#
PRINT USING "[##.##]"; n#
PRINT "|"
f## = d#
PRINT USING "[##.##]"; f##
PRINT "|"
PRINT USING "[##][##]"; 1; LEFT$("a", -1); 3
PRINT "|"
PRINT USING CHR$(300); 1
PRINT "|"
PRINT USING "[##]"; 1; SQR(-1); 2
PRINT "|"
PRINT "end"
SYSTEM

handler:
PRINT "err"; ERR;
RESUME NEXT
