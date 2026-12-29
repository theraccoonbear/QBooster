' libretro: a tune of two seconds, and 30 frames into it a sound of half a second on another voice, on the right (docs/adr/1622-*.md)
$CONSOLE:ONLY
DEFLNG A-Z
PLAY "MBT120L4CDEF"
FOR i = 1 TO 30: _LIMIT 60: NEXT
SOUND 880, 9.1, , 1, , , 1
DO: _LIMIT 60: LOOP UNTIL PLAY(0) + PLAY(1) = 0
SYSTEM
