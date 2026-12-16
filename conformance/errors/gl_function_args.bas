' expect: conformance/errors/gl_function_args.bas:3: error: _GLISENABLED is not supported: OpenGL (_GL) is excluded (ADR-1317)
$CONSOLE:ONLY
x& = _glIsEnabled(1)
SYSTEM
