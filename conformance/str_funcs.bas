' LEFT$/RIGHT$ bounds, LTRIM$/RTRIM$, UCASE$/LCASE$, CHR$/ASC, SPACE$, STRING$, HEX$, embedded CHR$(0) and &H literals
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM s AS STRING
s = "abcdef"
PRINT "["; LEFT$(s, 0); "]["; LEFT$(s, 3); "]["; LEFT$(s, 6); "]["; LEFT$(s, 99); "]["; LEFT$(s, 2.5); "]["; LEFT$(s, 3.5); "]"
PRINT "["; RIGHT$(s, 0); "]["; RIGHT$(s, 3); "]["; RIGHT$(s, 6); "]["; RIGHT$(s, 99); "]["; RIGHT$("", 2); "]"
PRINT "["; LEFT$(s, -1); "]"
PRINT "["; RIGHT$(s, -1); "]"
PRINT "["; LTRIM$("  a b  "); "]["; RTRIM$("  a b  "); "]["; LTRIM$(""); "]["; RTRIM$("   "); "]["; LTRIM$(CHR$(9) + "x"); "]["; RTRIM$("x" + CHR$(9)); "]"
PRINT UCASE$("Hello, World 123 ~{}"); " "; LCASE$("Hello, World 123 @[]"); " "; UCASE$(CHR$(233) + "z")
PRINT ASC("A"); ASC("abc"); ASC("abc", 2); ASC("abc", 3); ASC(CHR$(255)); ASC(CHR$(0))
PRINT ASC("")
PRINT ASC("abc", 4)
PRINT ASC("abc", 0)
PRINT LEN(CHR$(0)); LEN(CHR$(65) + CHR$(0) + CHR$(66)); ASC(MID$("a" + CHR$(0) + "b", 2, 1)); INSTR("a" + CHR$(0) + "b", "b")
PRINT "["; CHR$(72); CHR$(105); "]"
PRINT "["; CHR$(256 + 65); "]"
PRINT "["; CHR$(-1); "]"
PRINT "["; SPACE$(3); "]["; SPACE$(0); "]"
PRINT "["; SPACE$(-1); "]"
PRINT "["; STRING$(3, 65); "]["; STRING$(2, "xyz"); "]["; STRING$(0, "a"); "]["; STRING$(2, 256 + 66); "]"
PRINT "["; STRING$(-1, 65); "]"
PRINT "["; STRING$(2, ""); "]"
PRINT HEX$(255); " "; HEX$(0); " "; HEX$(-1); " "; HEX$(-1&); " "; HEX$(-1&&); " "; HEX$(65535); " "; HEX$(2.5); " "; HEX$(3.5); " "; HEX$(-2.5!)
DIM i AS INTEGER, l AS LONG
i = -2: l = -2
PRINT HEX$(i); " "; HEX$(l); " "; HEX$(i + 0); " "; HEX$(4096 * 16)
PRINT &HFF; &H7FFF; &H8000; &HFFFF; &H10000; &H7FFFFFFF; &H80000000; &HFFFFFFFF; &H100000000; &HFF&; &HFFFF&; &HFFFF&&; &Hff
PRINT &O17; &B101
PRINT "end"
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT
