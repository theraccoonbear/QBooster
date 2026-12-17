' Precompiler flags with $DEBUG and $ASSERTS: _DEBUG_ 1, _ASSERTS_ 1, and _SOCKETS_ 1 (qb64pe's debugger support uses _OPENCLIENT), above the metacommands too
$CONSOLE:ONLY
$IF _DEBUG_ = 1 THEN
    PRINT "above: _DEBUG_ = 1"
$ELSE
    PRINT "above: _DEBUG_ <> 1"
$END IF
$IF _SOCKETS_ = 1 THEN
    PRINT "above: _SOCKETS_ = 1"
$ELSE
    PRINT "above: _SOCKETS_ <> 1"
$END IF
$IF _ASSERTS_ = 1 THEN
    PRINT "above: _ASSERTS_ = 1"
$ELSE
    PRINT "above: _ASSERTS_ <> 1"
$END IF
$DEBUG
$ASSERTS
$IF _DEBUG_ = 1 THEN
    PRINT "_DEBUG_ = 1"
$END IF
$IF _SOCKETS_ = 1 THEN
    PRINT "_SOCKETS_ = 1"
$END IF
$IF _ASSERTS_ = 1 THEN
    PRINT "_ASSERTS_ = 1"
$END IF
$IF _CONSOLE_ = 2 THEN
    PRINT "_CONSOLE_ = 2"
$END IF
SYSTEM
