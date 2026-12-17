' _ENCODEURL$ (reserved characters kept only where valid: path, query keys and values) and _DECODEURL$ (%XX, short and invalid escapes, % at the end)
$CONSOLE:ONLY
DIM s AS STRING, t AS STRING, i AS LONG
PRINT "["; _ENCODEURL$(""); "]"
PRINT "["; _ENCODEURL$("http://example.com/a b/c?x=1&y=2"); "]"
PRINT "["; _ENCODEURL$("http://h/p#f?q=a?b&c=d=e&&f"); "]"
PRINT "["; _ENCODEURL$("a=b&c"); "]["; _ENCODEURL$("?=&=&"); "]["; _ENCODEURL$("@[]:/#?@[]"); "]"
PRINT "["; _ENCODEURL$("-._~AZaz09!$'()*+,;% " + CHR$(34)); "]"
s = ""
FOR i = 0 TO 255: s = s + CHR$(i): NEXT
t = _ENCODEURL$(s)
PRINT LEN(t); t
PRINT _DECODEURL$(t) = s
PRINT "["; _DECODEURL$(""); "]["; _DECODEURL$("a%20b"); "]["; _DECODEURL$("%41%42%43"); "]["; _DECODEURL$("%4a%4A"); "]"
PRINT "["; _DECODEURL$("x%4"); "]["; _DECODEURL$("x%"); "]["; _DECODEURL$("%zz!"); "]["; _DECODEURL$("%4z!"); "]"
PRINT "["; _DECODEURL$("%%41"); "]["; _DECODEURL$("100%"); "]["; _DECODEURL$("a+b"); "]"
t = _DECODEURL$("%00%FF%-1%1")
PRINT LEN(t); ASC(t, 1); ASC(t, 2); ASC(t, 3); ASC(t, 4)
SYSTEM
