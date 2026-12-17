' $IF _SOCKETS_ is 1 in a program that uses _OPENCLIENT, above the use too (qb64pe compiles again with the sockets dependency)
$CONSOLE:ONLY
$IF _SOCKETS_ = 1 THEN
    PRINT "_SOCKETS_ = 1"
$ELSE
    PRINT "_SOCKETS_ <> 1"
$END IF
$IF _SOCKETS_ THEN
    PRINT "_SOCKETS_ true"
$END IF
$IF _EXPLICIT_ = 0 THEN
    PRINT "_EXPLICIT_ = 0"
$END IF
IF LEN(COMMAND$) > 1000 THEN PRINT _OPENCLIENT("TCP/IP:1:127.0.0.1")
SYSTEM
