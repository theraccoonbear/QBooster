' PRINT USING ** (asterisk fill), $$ (floating dollar) and **$ (both): width, negatives, fractions, commas, signs and overflow
$CONSOLE:ONLY
PRINT USING "[**]"; 5
PRINT USING "[**##]"; 5
PRINT USING "[**##]"; -5
PRINT USING "[**##.##]"; 1.5
PRINT USING "[**##.##]"; -1.5
PRINT USING "[**##.##]"; .5
PRINT USING "[**##]"; 12345
PRINT USING "[**#,###]"; 1234
PRINT USING "[**#,###]"; 12
PRINT USING "[**.##]"; .5
PRINT USING "[+**##]"; 5
PRINT USING "[**##-]"; -5
PRINT USING "[$$]"; 5
PRINT USING "[$$##]"; 5
PRINT USING "[$$##]"; -5
PRINT USING "[$$##.##]"; 12.5
PRINT USING "[$$##.##]"; -12.5
PRINT USING "[$$##.##]"; .5
PRINT USING "[$$##]"; 12345
PRINT USING "[$$#,###.##]"; 1234.5
PRINT USING "[$$.##]"; .5
PRINT USING "[+$$##]"; 5
PRINT USING "[$$##+]"; -5
PRINT USING "[**$]"; 5
PRINT USING "[**$##]"; 5
PRINT USING "[**$##]"; -5
PRINT USING "[**$##.##]"; 12.5
PRINT USING "[**$##.##]"; -12.5
PRINT USING "[**$##.##]"; .5
PRINT USING "[**$##]"; 12345
PRINT USING "[**$#,###.##]"; 1234.5
PRINT USING "[**$##-]"; -5
PRINT USING "[*##]"; 5
PRINT USING "[$##]"; 5
PRINT USING "[*$##]"; 5
SYSTEM
