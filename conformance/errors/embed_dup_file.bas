' expect: conformance/errors/embed_dup_file.bas:4: error: File 'conformance/errors/../assets/embed_text.txt' was already embedded in line 3
$CONSOLE:ONLY
$EMBED:'./../assets/embed_text.txt':'TXT'
$EMBED:'./../assets/embed_text.txt':'OTHER'
