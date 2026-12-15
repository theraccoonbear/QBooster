' Probes: $EMBED:'path':'NAME' and _EMBEDDED$("NAME"): LEN and byte values of a text file, a binary file holding bytes 0, 13, 10, 255, an empty file, and several embeds in one program. A path starting with ./ resolves relative to this source file's directory (qb64pe.bas, the $EMBED branch: path.source$ in non-IDE mode); a path with a slash but no ./ prefix is not source-relative (it failed from both the repo root and the source dir when blessed), so the cases use ./.
$CONSOLE:ONLY
$EMBED:'./assets/embed_text.txt':'TXT'
$EMBED:'./assets/embed_bin.dat':'BIN'
$EMBED:'./assets/embed_empty.dat':'EMPTY'
DIM s AS STRING, i AS INTEGER
s = _EMBEDDED$("TXT")
PRINT "TXT len ="; LEN(s)
PRINT "TXT first 5: "; LEFT$(s, 5)
PRINT "TXT ascii of byte 14 (LF):"; ASC(s, 14)
PRINT "TXT line1: "; MID$(s, 1, INSTR(s, CHR$(10)) - 1)
s = _EMBEDDED$("BIN")
PRINT "BIN len ="; LEN(s)
FOR i = 1 TO LEN(s)
    PRINT "BIN byte"; i; "="; ASC(s, i)
NEXT i
PRINT "BIN has CR LF at 2:"; (MID$(s, 2, 2) = CHR$(13) + CHR$(10))
PRINT "BIN INSTR chr0:"; INSTR(s, CHR$(0)); "chr255:"; INSTR(s, CHR$(255)); "chr26:"; INSTR(s, CHR$(26))
s = _EMBEDDED$("EMPTY")
PRINT "EMPTY len ="; LEN(s)
PRINT "TXT again len ="; LEN(_EMBEDDED$("TXT")); " BIN again len ="; LEN(_EMBEDDED$("BIN"))
SYSTEM
