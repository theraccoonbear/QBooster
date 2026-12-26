' _CV with _BYTE, the _UNSIGNED types, _OFFSET and _BIT on a string shorter than the type is error 5; the result is 0 and the program goes on
$CONSOLE:ONLY
ON ERROR GOTO h
Print _CV(_BYTE, "")
Print _CV(_UNSIGNED _BYTE, "")
Print _CV(_UNSIGNED INTEGER, "A")
Print _CV(_UNSIGNED LONG, "ABC")
Print _CV(_UNSIGNED _INTEGER64, "ABCDEFG")
Print _CV(_OFFSET, "ABCDEFG")
Print _CV(_UNSIGNED _OFFSET, "ABCDEFG")
Print _CV(_BIT, "")
Print _CV(_UNSIGNED _BIT, "")
Print _CV(_UNSIGNED INTEGER, "AB")
SYSTEM

h:
Print "error"; Err; "line"; _ErrorLine
Resume Next
