' expect: conformance/errors/inflate_args.bas:3: error: Incorrect number of arguments - Reference: _INFLATE$(stringToDecompress$[, originalSize&])
$CONSOLE:ONLY
PRINT _INFLATE$("a", 1, 2)
SYSTEM
