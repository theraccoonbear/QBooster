' Probes b() = a() between numeric arrays of different types: the first element converts as a store into an element of b would
$CONSOLE:ONLY
DIM h%(2), k&(2)
h%(0) = -5: h%(1) = 6
k&() = h%()
PRINT k&(0); k&(1)
DIM s!(1), i%(1)
s!(0) = 2.5
i%() = s!()
PRINT i%(0)
s!(0) = 3.5
i%() = s!()
PRINT i%(0)
DIM d#(1), l&(1)
d#(0) = -7.5
l&() = d#()
PRINT l&(0)
l&(0) = 123456789
d#() = l&()
PRINT d#(0)
DIM u~%%(1), n%(1)
n%(0) = 300
u~%%() = n%()
PRINT u~%%(0)
DIM g!(1)
d#(0) = 1.1
g!() = d#()
PRINT g!(0)
DIM x~&&(1), y&&(1)
y&&(0) = -1
x~&&() = y&&()
PRINT x~&&(0)
SYSTEM
