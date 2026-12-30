' libretro: a tune of two seconds, and 30 frames into it a sound of half a second on another voice, on the right (docs/adr/1622-*.md)
' The 30 are frames the frontend asks for, not time: it has no clock, and how many it asks for in half a second depends on the machine.
DEFLNG A-Z
SCREEN _NEWIMAGE(64, 64, 32)
PLAY "MBT120L4CDEF"
FOR i = 1 TO 30: _DISPLAY: NEXT
SOUND 880, 9.1, , 1, , , 1
DO: _LIMIT 60: LOOP UNTIL PLAY(0) + PLAY(1) = 0
SYSTEM
