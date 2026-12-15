' MID$ function and statement bounds, INSTR with and without start, _INSTRREV, empty strings
$CONSOLE:ONLY
ON ERROR GOTO bad
DIM s AS STRING, t AS STRING
s = "Hello, World"
PRINT "["; MID$(s, 1, 5); "]["; MID$(s, 8); "]["; MID$(s, 12, 5); "]["; MID$(s, 13); "]["; MID$(s, 20, 2); "]"
PRINT "["; MID$(s, 3, 0); "]["; MID$(s, 5, 100); "]["; MID$("", 1, 1); "]["; MID$(s, 2.5, 1.5); "]"
PRINT "["; MID$(s, 0, 2); "]"
PRINT "["; MID$(s, -1); "]"
PRINT "["; MID$(s, 2, -1); "]"
PRINT INSTR(s, "o"); INSTR(s, "World"); INSTR(s, "xyz"); INSTR(s, ""); INSTR("", ""); INSTR("", "a")
PRINT INSTR(5, s, "o"); INSTR(6, s, "o"); INSTR(9, s, "o"); INSTR(12, s, "d"); INSTR(13, s, "d"); INSTR(20, s, "d")
PRINT INSTR(1, s, ""); INSTR(5, s, ""); INSTR(12, s, ""); INSTR(13, s, ""); INSTR(14, s, "")
PRINT INSTR(0, s, "o")
PRINT INSTR(-1, s, "o")
PRINT _INSTRREV(s, "o"); _INSTRREV(s, "l"); _INSTRREV(s, "xyz"); _INSTRREV(s, ""); _INSTRREV("", "")
PRINT _INSTRREV(8, s, "o"); _INSTRREV(5, s, "o"); _INSTRREV(4, s, "o"); _INSTRREV(1, s, "H"); _INSTRREV(100, s, "d")
PRINT _INSTRREV(0, s, "o")
PRINT _INSTRREV(-1, s, "o")
t = "abcdef"
MID$(t, 2, 2) = "XY": PRINT t
MID$(t, 5) = "123456": PRINT t
MID$(t, 1, 10) = "q": PRINT t
MID$(t, 6) = "Z": PRINT t
MID$(t, 3, 0) = "nothing": PRINT t
MID$(t, 7) = "past"
PRINT t
MID$(t, 0) = "zero"
PRINT t
PRINT "end"
SYSTEM
bad:
PRINT "error"; ERR
RESUME NEXT
