' NOT as the right operand of every binary operator, and its precedence there
$CONSOLE:ONLY
DIM a AS LONG, b AS LONG, c AS LONG
a = 7: b = 2: c = 5
PRINT "add"; a + NOT b
PRINT "sub"; a - NOT b
PRINT "mul"; a * NOT b
PRINT "div"; a / NOT b
PRINT "idiv"; a \ NOT b
PRINT "mod"; a MOD NOT b
PRINT "pow"; a ^ NOT b
PRINT "eq"; a = NOT b
PRINT "ne"; a <> NOT b
PRINT "lt"; a < NOT b
PRINT "gt"; a > NOT b
PRINT "le"; a <= NOT b
PRINT "ge"; a >= NOT b
PRINT "and"; a AND NOT b
PRINT "or"; a OR NOT b
PRINT "xor"; a XOR NOT b
PRINT "eqv"; a EQV NOT b
PRINT "imp"; a IMP NOT b
PRINT "neg"; -NOT b
PRINT "negneg"; - -NOT b
PRINT "notneg"; NOT -b
PRINT "notnot"; NOT NOT b
PRINT "notnotnot"; NOT NOT NOT b
PRINT "add-neg"; a + -NOT b
PRINT "negfirst"; -a + NOT b
PRINT "add-tail-add"; a + NOT b + c
PRINT "add-tail-mul"; a + NOT b * c
PRINT "mul-tail-add"; a * NOT b + c
PRINT "mul-tail-pow"; a * NOT b ^ 2
PRINT "pow-tail-add"; a ^ NOT b + c
PRINT "add-tail-eq"; a + NOT b = c
PRINT "add-tail-eq2"; a + NOT b = -9
PRINT "add-tail-lt"; a + NOT b < c
PRINT "eq-tail-eq"; a = NOT b = c
PRINT "add-tail-and"; a + NOT b AND c
PRINT "add-tail-or"; a + NOT b OR c
PRINT "and-tail-or"; a AND NOT b OR c
PRINT "and-tail-and"; a AND NOT b AND c
PRINT "or-tail-and"; a OR NOT b AND c
PRINT "xor-tail-eq"; a XOR NOT b = c
PRINT "not-eq"; NOT a = b
PRINT "not-add"; NOT a + b
PRINT "not-mul"; NOT a * b
PRINT "not-and"; NOT a AND b
PRINT "not-or"; NOT a OR b
PRINT "not-lt"; NOT a < b
PRINT "not-pow"; NOT a ^ b
PRINT "not-mod"; NOT a MOD b
PRINT "not-idiv"; NOT a \ b
PRINT "not-imp"; NOT a IMP b
PRINT "not-eqv"; NOT a EQV b
PRINT "not-xor"; NOT a XOR b
PRINT "paren"; a + (NOT b)
PRINT "const"; 7 + NOT 2
PRINT "neg-term"; -a + NOT b
PRINT "T"; -a - NOT b * c
PRINT "add-notnot"; a + NOT NOT b + c
PRINT "add-not-neg"; a + NOT -b + c
PRINT "lt-tail-lt"; a < NOT b < c
PRINT "sub-tail-ne"; a - NOT b <> c
PRINT "idiv-tail-add"; a \ NOT b + c
PRINT "mod-tail-add"; 100 MOD NOT b + c
PRINT "if";(a > NOT b) AND (c < NOT b)
IF a + NOT b < 0 THEN PRINT "if-lt"
SYSTEM
