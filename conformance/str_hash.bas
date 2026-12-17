' _CRC32 and _ADLER32 (_UNSIGNED LONG) and _MD5$ (upper-case hex) of the empty string, short and long text, every byte value and lengths around MD5's 56- and 64-byte block edges
$CONSOLE:ONLY
DIM s AS STRING, i AS LONG, c AS _UNSIGNED LONG
PRINT _CRC32(""); _ADLER32(""); _MD5$("")
PRINT _CRC32("a"); _ADLER32("a"); _MD5$("a")
PRINT _CRC32("123456789"); _ADLER32("123456789"); _MD5$("123456789")
PRINT _CRC32("The quick brown fox jumps over the lazy dog"); _ADLER32("Wikipedia"); _MD5$("The quick brown fox jumps over the lazy dog")
s = ""
FOR i = 0 TO 255: s = s + CHR$(i): NEXT
PRINT _CRC32(s); _ADLER32(s); _MD5$(s)
s = STRING$(6000, 255)
PRINT _CRC32(s); _ADLER32(s); _MD5$(s)
FOR i = 54 TO 66
    PRINT i; _MD5$(STRING$(i, "x"))
NEXT
PRINT _MD5$(STRING$(119, "y")); " "; _MD5$(STRING$(120, "y")); " "; _MD5$(STRING$(128, "y"))
c = _CRC32("abc")
PRINT c; _CRC32("abc") > 0; HEX$(_CRC32("abc")); LEN(_MD5$("abc"))
SYSTEM
