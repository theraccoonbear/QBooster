' RMDIR: removes an empty directory; a string expression as the path; the directory is gone afterwards; trailing slash; nested directories
$CONSOLE:ONLY
DIM d AS STRING
MKDIR "rmd_one"
PRINT _DIREXISTS("rmd_one")
RMDIR "rmd_one"
PRINT _DIREXISTS("rmd_one")

d = "rmd_" + "two"
MKDIR d
RMDIR d
PRINT _DIREXISTS(d)

MKDIR "rmd_slash"
RMDIR "rmd_slash/"
PRINT _DIREXISTS("rmd_slash")

MKDIR "rmd_outer"
MKDIR "rmd_outer/inner"
PRINT _DIREXISTS("rmd_outer/inner")
RMDIR "rmd_outer/inner"
PRINT _DIREXISTS("rmd_outer/inner"); _DIREXISTS("rmd_outer")
RMDIR "rmd_outer"
PRINT _DIREXISTS("rmd_outer")

MKDIR "rmd_again"
RMDIR "rmd_again"
MKDIR "rmd_again"
PRINT _DIREXISTS("rmd_again")
RMDIR "rmd_again"
PRINT "end"
SYSTEM
