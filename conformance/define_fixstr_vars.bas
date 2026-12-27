' _DEFINE ... AS STRING * n: unsuffixed names typed as fixed-length strings, beside the same names with $ and with other suffixes
$CONSOLE:ONLY
_DEFINE S AS STRING * 4
s = "abcdefg"
PRINT "["; s; "]"; LEN(s)
s = "ab"
PRINT "["; s; "]"; LEN(s)
s$ = "hello"
PRINT "["; s$; "]"; LEN(s$)
PRINT "["; s; "]"; LEN(s)
ss = "xy"
PRINT "["; ss; "]"; LEN(ss)
ss$ = "xyz"
PRINT "["; ss; "]"; LEN(ss); "["; ss$; "]"; LEN(ss$)
s% = 7
PRINT s%; s
sn = "1234"
PRINT VAL(sn) + 1
MID$(s, 2, 1) = "Z"
PRINT s
s = s + "!!"
PRINT "["; s; "]"; LEN(s)
t = 5.5
PRINT t
SYSTEM
