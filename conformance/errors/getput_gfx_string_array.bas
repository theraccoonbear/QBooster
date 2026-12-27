' expect: conformance/errors/getput_gfx_string_array.bas:4: error: PUT with coordinates into an array of STRING is not supported
$CONSOLE:ONLY
DIM s(10) AS STRING
PUT (0, 0), s, PSET
