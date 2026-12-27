' expect: conformance/errors/asc_stmt_empty_position.bas:4: error: Expected ASC ( ... , ... ) = ...
$CONSOLE:ONLY
DIM s AS STRING
ASC(s, ) = 65
SYSTEM
