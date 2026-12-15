' expect: conformance/errors/embed_undefined.bas:4: error: Embed-Handle 'NOPE' is undefined (check your $EMBED lines)
$CONSOLE:ONLY
$EMBED:'./../assets/embed_text.txt':'TXT'
PRINT LEN(_EMBEDDED$("NOPE"))
