' expect: conformance/errors/embed_case.bas:4: error: Embed-Handle 'txt' is undefined (check your $EMBED lines)
$CONSOLE:ONLY
$EMBED:'./../assets/embed_text.txt':'TXT'
PRINT LEN(_EMBEDDED$("txt"))
