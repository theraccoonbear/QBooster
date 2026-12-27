' expect: conformance/errors/meta_versioninfo_badkey.bas:3: error: Invalid key. (Use FILEVERSION#, PRODUCTVERSION#, CompanyName, FileDescription, FileVersion, InternalName, LegalCopyright, LegalTrademarks, OriginalFilename, ProductName, ProductVersion, Comments or Web)
$CONSOLE:ONLY
$VERSIONINFO:Foo=1
PRINT 1
