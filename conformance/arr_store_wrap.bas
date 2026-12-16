' probes: an integer literal that does not fit an array element's type wraps on store (#102)
$CONSOLE:ONLY
Dim b(3) As _Byte
Dim ub(3) As _Unsigned _Byte
Dim i(3) As Integer
Dim ui(3) As _Unsigned Integer
Dim l(3) As Long
Dim ul(3) As _Unsigned Long
Dim i64(3) As _Integer64
Dim u64(3) As _Unsigned _Integer64
b(1) = 200
ub(1) = 300
ub(2) = -1
i(1) = 40000
ui(1) = 70000
ui(2) = -2
l(1) = 3000000000
ul(1) = 5000000000
ul(2) = -3
i64(1) = 9223372036854775807
u64(1) = -4
Print b(1); ub(1); ub(2); i(1); ui(1); ui(2); l(1); ul(1); ul(2); i64(1); u64(1)
Dim k As Integer
k = 2
ui(k) = 65537
ub(k + 1) = 256 + 7
Print ui(2); ub(3)
SYSTEM
