' host handshake: the END prompt waits on part of a line until the pipe's writer closes it, then reads to the end of input
' host: --pipe --feed 1 ab --close 3
$CONSOLE:ONLY
PRINT "x"
END
