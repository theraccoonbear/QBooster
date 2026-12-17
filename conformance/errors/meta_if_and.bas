' expect: conformance/errors/meta_if_and.bas:3: error: unsupported $IF condition 'VERSION >= 4.0 AND LINUX THEN'
$CONSOLE:ONLY
$IF VERSION >= 4.0 AND LINUX THEN
PRINT "yes"
$END IF
SYSTEM
