' PRINT USING literal text: text before, between and after fields, _ escapes of format characters and of _, a trailing _, characters that only look like fields (+, -, *, $, . alone)
$CONSOLE:ONLY
PRINT USING "Total: ##"; 5
PRINT USING "## items"; 5
PRINT USING "a ## b ## c"; 1; 2
PRINT USING "_##"; 5
PRINT USING "__##"; 5
PRINT USING "_!&"; "x"
PRINT USING "_&!"; "x"
PRINT USING "_\ \&"; "x"
PRINT USING "##_"; 5
PRINT USING "##__"; 5
PRINT USING "_#_###"; 5
PRINT USING "## %"; 5
PRINT USING "+ ##"; 5
PRINT USING "- ##"; 5
PRINT USING "* ##"; 5
PRINT USING "$ ##"; 5
PRINT USING ". ##"; 5
PRINT USING "^^^^ ##"; 5
PRINT USING "Name: & Age: ###"; "Ann"; 42
PRINT USING "##" + "." + "#"; 2.25
f$ = "<#.#>"
PRINT USING f$; 1.25
PRINT USING f$ + f$; 1.25; 2.5
SYSTEM
