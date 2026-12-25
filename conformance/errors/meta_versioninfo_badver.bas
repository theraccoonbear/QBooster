' expect: conformance/errors/meta_versioninfo_badver.bas:3: error: Expected $VERSIONINFO:FILEVERSION#=#,#,#,# (4 comma-separated numeric values: major, minor, revision and build)
$CONSOLE:ONLY
$VERSIONINFO:FileVersion#=1,2,3
PRINT 1
