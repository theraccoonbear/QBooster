' expect: conformance/errors/embed_dup_handle.bas:4: error: Embed-Handle 'TXT' is already used in line 3
$CONSOLE:ONLY
$EMBED:'./../assets/embed_text.txt':'TXT'
$EMBED:'./../assets/embed_bin.dat':'TXT'
