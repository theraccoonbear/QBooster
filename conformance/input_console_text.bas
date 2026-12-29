' Console LINE INPUT and INPUT of lines as a person types or pastes them: longer than a read of the console, characters of more than one byte, tabs, spaces at both ends, empty lines
' requires: console-input
$CONSOLE:ONLY
'< word0000,"word0001,"word0002,"word0003,"word0004,"word0005,"word0006,"word0007,"word0008,"word0009,"word0010,"word0011,"word0012,"word0013,"word0014,"word0015,"word0016,"word0017,"word0018,"word0019,"word0020,"word0021,"word0022,"word0023,"word0024,"word0025,"word0026,"word0027,"word0028,"word0029,"word0030,"word0031,"word0032,"word0033,"word0034,"word0035,"word0036,"word0037,"word0038,"word0039,"word0040,"word0041,"word0042,"word0043,"word0044,"word0045,"word0046,"word0047,"word0048,"word0049,"word0050,"word0051,"word0052,"word0053,"word0054,"word0055,"word0056,"word0057,"word0058,"word0059,"word0060,"word0061,"word0062,"word0063,"word0064,"word0065,"word0066,"word0067,"word0068,"word0069,"word0070,"word0071,"word0072,"word0073,"word0074,"word0075,"word0076,"word0077,"word0078,"word0079,"word0080,"word0081,"word0082,"word0083,"word0084,"word0085,"word0086,"word0087,"word0088,"word0089,"word0090,"word0091,"word0092,"word0093,"word0094,"word0095,"word0096,"word0097,"word0098,"word0099,"word0100,"word0101,"word0102,"word0103,"word0104,"word0105,"word0106,"word0107,"word0108,"word0109,"word0110,"word0111,"word0112,"word0113,"word0114,"word0115,"word0116,"word0117,"word0118,"word0119,"word0120,"word0121,"word0122,"word0123,"word0124,"word0125,"word0126,"word0127,"word0128,"word0129,"word0130,"word0131,"word0132,"word0133,"word0134,"word0135,"word0136,"word0137,"word0138,"word0139,"word0140,"word0141,"word0142,"word0143,"word0144,"word0145,"word0146,"word0147,"word0148,"word0149,"
'< Zoë, größer; 日本語 – “ok”
'< Zoë,größer
'< a	b		c
'<   two spaces  
'<
'<
'<
'< 12,Zoë
DIM s AS STRING, t AS STRING, n AS LONG
LINE INPUT "long"; s
PRINT "|"; LEN(s); LEFT$(s, 20); "|"; MID$(s, 1015, 20); "|"; RIGHT$(s, 20); "|"
LINE INPUT "bytes: ", s
PRINT "|["; s; "]"; LEN(s)
INPUT "two"; s, t
PRINT "|["; s; "]["; t; "]"; LEN(s); LEN(t)
LINE INPUT s
PRINT "|["; s; "]"; LEN(s)
LINE INPUT s
PRINT "|["; s; "]"; LEN(s)
LINE INPUT s
PRINT "|["; s; "]"; LEN(s)
INPUT s
PRINT "|["; s; "]"; LEN(s)
INPUT n
PRINT "|"; n
INPUT "mixed"; n, s
PRINT "|"; n; "["; s; "]"
SYSTEM
