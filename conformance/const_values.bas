' CONST: values that are not exactly representable in the type, near the limits of each type, and negative zero (the generated C must compile warning-free)
$CONSOLE:ONLY
CONST sgl! = 16777217
CONST sgl2! = 16777216.5
CONST sgl3! = -16777217
CONST sgl4! = 0.1
CONST sgl5! = 9223372036854775807
CONST sgl6! = 18446744073709551615
CONST sgl7! = 3.4E38
CONST dbl# = 9007199254740993
CONST dbl2# = 9223372036854775807
CONST dbl3# = -9223372036854775807
CONST dbl4# = 0.1
CONST dbl5# = 1.7976931348623157E308
CONST fl## = 9007199254740993
CONST fl2## = 9223372036854775807
CONST fl3## = 0.1
CONST fl4## = 1.5
CONST i16% = 32767
CONST i16b% = -32768
CONST i16c% = 40000
CONST i16d% = 1E30
CONST i32& = 2147483647
CONST i32b& = -2147483648
CONST i32c& = 1E10
CONST i32d& = -1E30
CONST i64&& = 9223372036854775807
CONST i64b&& = -9223372036854775807 - 1
CONST i64c&& = 1E19
CONST i64d&& = -1E19
CONST i8%% = 127
CONST i8b%% = -128
CONST i8c%% = 200
CONST u8~%% = 255
CONST u8b~%% = -1
CONST u16~% = 65535
CONST u16b~% = 70000
CONST u32~& = 4294967295
CONST u32b~& = -1
CONST u32c~& = 3E9
CONST u64~&& = 9223372036854775807
CONST u64b~&& = -1
CONST u64c~&& = &HFFFFFFFFFFFFFFFF
CONST nz! = -0
CONST nz2! = -0.0
CONST nz3# = -0.0
CONST nz4## = -0.0
CONST nz5 = -0
CONST nz6% = -0.4
CONST half% = 2.5
CONST half2& = 3.5
CONST half3&& = -2.5
PRINT sgl!; sgl2!; sgl3!; sgl4!; sgl5!; sgl6!; sgl7!
PRINT dbl#; dbl2#; dbl3#; dbl4#; dbl5#
PRINT fl##; fl2##; fl3##; fl4##
PRINT i16%; i16b%; i16c%; i16d%
PRINT i32&; i32b&; i32c&; i32d&
PRINT i64&&; i64b&&; i64c&&; i64d&&
PRINT i8%%; i8b%%; i8c%%
PRINT u8~%%; u8b~%%; u16~%; u16b~%
PRINT u32~&; u32b~&; u32c~&
PRINT u64~&&; u64b~&&; u64c~&&
PRINT nz!; nz2!; nz3#; nz4##; nz5; nz6%
PRINT 1 / nz!; 1 / nz2!; 1 / nz3#
PRINT half%; half2&; half3&&
PRINT sgl! + 1; sgl! * 2; dbl# + 1; i32& + 1; i16% + 1; u16~% + 1
SYSTEM
