' Lower-case $debug with $asserts, both written after a statement
$CONSOLE:ONLY
PRINT "start"
$debug
$asserts
_ASSERT 1, "fine"
PRINT "passed"
SYSTEM
