/* The kit's glue reads the address range of a module's read-only data from the exports
 * __rodata_start and __rodata_end, and keeps the text of the strings in it (docs/adr/1728-*.md). LLVM's
 * linker defines the two symbols in the kit's version, but not in the interim compiler's, 22. With this
 * object the range is empty: the glue keeps no text and reads each string when it is used. */
const char __rodata_start = 0;
extern const char __rodata_end __attribute__((alias("__rodata_start")));
