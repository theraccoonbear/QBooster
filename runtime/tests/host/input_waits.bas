' host handshake: INPUT on the screen waits 9 ms between two looks at the keys, so it leaves the processor alone; the poll budget never runs out here, so every step is a wait (docs/adr/1599-*.md)
' host: --budget 1000000000000 --stop-after 6
$CONSOLE
'> wait never-created
_DEST _CONSOLE
PRINT "before"
_DEST 0
INPUT a$
SYSTEM
