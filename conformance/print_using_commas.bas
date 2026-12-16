' PRINT USING thousands separators: a , among the # before the point, with fractions, negatives, small values, overflow, and a , after the point
$CONSOLE:ONLY
PRINT USING "[#,###]"; 1234
PRINT USING "[#,###]"; 123
PRINT USING "[##,###]"; 1234
PRINT USING "[####,]"; 1234
PRINT USING "[,####]"; 1234
PRINT USING "[#,#]"; 12
PRINT USING "[#,###,###]"; 1234567
PRINT USING "[##,###,###]"; 1234567
PRINT USING "[#,###,###]"; 12345678
PRINT USING "[#,###]"; 12345
PRINT USING "[#,###]"; -1234
PRINT USING "[##,###]"; -1234
PRINT USING "[###,###]"; -1234
PRINT USING "[#,###.##]"; 1234.5
PRINT USING "[##,###.##]"; -1234.567
PRINT USING "[#,###.##]"; .5
PRINT USING "[#,###.##]"; 0
PRINT USING "[#,###]"; 999.5
PRINT USING "[#,###]"; 9999.5
PRINT USING "[#,###,###,###,###]"; 123456789012345
PRINT USING "[#,]"; 5
PRINT USING "[##,]"; 12345
PRINT USING "[#.#,#]"; 1.25
SYSTEM
