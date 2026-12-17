' _BASE64ENCODE$ of 0 to 5 bytes and of every byte value, and _BASE64DECODE$ of valid, padded, unpadded, non-canonical and invalid text (strict: an empty result)
$CONSOLE:ONLY
DIM s AS STRING, t AS STRING, i AS LONG
FOR i = 0 TO 5
    PRINT "["; _BASE64ENCODE$(LEFT$("Hello", i)); "]"
NEXT
s = ""
FOR i = 0 TO 255: s = s + CHR$(i): NEXT
t = _BASE64ENCODE$(s)
PRINT LEN(t); t
PRINT _BASE64DECODE$(t) = s; LEN(_BASE64DECODE$(t))
PRINT "["; _BASE64DECODE$(""); "]["; _BASE64DECODE$("SGVsbG8="); "]["; _BASE64DECODE$("SGVsbA=="); "]["; _BASE64DECODE$("SGVs"); "]"
PRINT "["; _BASE64DECODE$("SGVsbA"); "]["; _BASE64DECODE$("SGVsbA="); "]["; _BASE64DECODE$("SGVsbG8"); "]["; _BASE64DECODE$("SGV"); "]"
PRINT "["; _BASE64DECODE$("SGVsbB=="); "]["; _BASE64DECODE$("SGVsbG9="); "]["; _BASE64DECODE$("QQ=="); "]["; _BASE64DECODE$("QR=="); "]"
PRINT "["; _BASE64DECODE$("Q==="); "]["; _BASE64DECODE$("===="); "]["; _BASE64DECODE$("SG=s"); "]["; _BASE64DECODE$("SG Vs"); "]"
PRINT "["; _BASE64DECODE$("SGVs" + CHR$(10)); "]["; _BASE64DECODE$("SGVs" + CHR$(0) + "Ab="); "]["; _BASE64DECODE$("SG-s"); "]["; _BASE64DECODE$("SG_s"); "]"
t = _BASE64DECODE$("+/+/")
PRINT LEN(t); ASC(t, 1); ASC(t, 2); ASC(t, 3)
t = _BASE64DECODE$("AAAA")
PRINT LEN(t); ASC(t, 1); ASC(t, 3)
PRINT "["; _BASE64DECODE$(_BASE64ENCODE$("a" + CHR$(0) + "b")) = "a" + CHR$(0) + "b"; "]"
SYSTEM
