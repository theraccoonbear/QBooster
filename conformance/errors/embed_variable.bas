' expect: conformance/errors/embed_variable.bas:5: error: Embed-Handle must be a single literal string in quotes, not a variable
$CONSOLE:ONLY
$EMBED:'./../assets/embed_text.txt':'TXT'
DIM h AS STRING: h = "TXT"
PRINT LEN(_EMBEDDED$(h))
