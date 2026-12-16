' PRINT USING sign fields: leading +, trailing +, trailing -, on positive, negative and zero values, with fractions and overflow; a leading - is literal text
$CONSOLE:ONLY
PRINT USING "[+##]"; 5
PRINT USING "[+##]"; -5
PRINT USING "[+##]"; 0
PRINT USING "[+#]"; 12
PRINT USING "[+#]"; -12
PRINT USING "[##+]"; 5
PRINT USING "[##+]"; -5
PRINT USING "[##-]"; 5
PRINT USING "[##-]"; -5
PRINT USING "[#-]"; -5
PRINT USING "[#-]"; -12
PRINT USING "[+##.##]"; 3.14159
PRINT USING "[+##.##]"; -3.14159
PRINT USING "[##.##+]"; 3.14159
PRINT USING "[##.##+]"; -3.14159
PRINT USING "[##.##-]"; 3.14159
PRINT USING "[##.##-]"; -3.14159
PRINT USING "[.##-]"; -.5
PRINT USING "[+.##]"; -.5
PRINT USING "[+.##]"; .5
PRINT USING "[-##]"; 5
PRINT USING "[-##]"; -5
PRINT USING "[+##+]"; 5
PRINT USING "[+##-]"; -5
PRINT USING "[##+-]"; -5
PRINT USING "[+,##]"; 5
PRINT USING "[+#,###]"; -1234
PRINT USING "[#,###-]"; -1234
SYSTEM
