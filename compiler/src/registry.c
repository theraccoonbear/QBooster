/* Builtin function and statement tables of the feature groups (ext.h). */
#include "ext.h"

#include <ctype.h>
#include <stddef.h>
#include <string.h>

#define GROUP(g) extern const Builtin g##_funcs[]; extern const StmtDef g##_stmts[];
#include "groups.def"
#undef GROUP

static const Builtin *const func_tables[] = {
#define GROUP(g) g##_funcs,
#include "groups.def"
#undef GROUP
    NULL};

static const StmtDef *const stmt_tables[] = {
#define GROUP(g) g##_stmts,
#include "groups.def"
#undef GROUP
    NULL};

const Builtin *bi_lookup(const char *name) {
    for (int t = 0; func_tables[t]; t++)
        for (const Builtin *b = func_tables[t]; b->name; b++)
            if (!strcmp(b->name, name))
                return b;
    return NULL;
}

/* qb64pe 4.5.0 reports a builtin function that needs arguments, written where a variable is
 * stored to, as "Incorrect number of arguments - Reference: " and this text (#274,
 * conformance/errors/builtin_name_*). A builtin that is not listed may be used bare. */
static const struct {
    const char *name;
    const char *ref;
} bi_refs[] = {
    {"LBOUND", "LBOUND(arrayName[, dimension%])"},
    {"UBOUND", "UBOUND(arrayName[, dimension%])"},
    {"_EMBEDDED$", "_EMBEDDED$(\"handle\")"},
    {"ENVIRON$", "ENVIRON$(listIndex%) or ENVIRON$(systemID$)"},
    {"INPUT$", "INPUT$(numberOfBytes%[, fileOrPortNumber])"},
    {"EOF", "EOF(fileNumber&)"},
    {"LOF", "LOF(fileNumber&)"},
    {"SEEK", "SEEK(filenumber&)"},
    {"LOC", "LOC(fileOrPortNumber%)"},
    {"_FILEEXISTS", "_FILEEXISTS(fileName$)"},
    {"_DIREXISTS", "_DIREXISTS(path$)"},
    {"_READFILE$", "_READFILE$(fileSpec$)"},
    {"_OPENCLIENT", "_OPENCLIENT(\"TCP/IP:port:address\")"},
    {"_NEWIMAGE", "_NEWIMAGE(width&, height&, mode)"},
    {"_COPYIMAGE", "_COPYIMAGE(imageHandle&[, mode])"},
    {"POINT", "POINT(x, y) or POINT({0|1|2|3})"},
    {"_LOADIMAGE", "_LOADIMAGE(fileName$[, [mode&][, requirements$]])"},
    {"_RGB", "_RGB(red&, green&, blue&[, imageHandle&])"},
    {"_RGBA", "_RGBA(red&, green&, blue&, alpha&[, imageHandle&])"},
    {"_RGBA32", "_RGBA32(red&, green&, blue&, alpha&)"},
    {"_RED32", "_RED32(rgbaColor&)"},
    {"_GREEN32", "_GREEN32(rgbaColor&)"},
    {"_BLUE32", "_BLUE32(rgbaColor&)"},
    {"_ALPHA32", "_ALPHA32(rgbaColor&)"},
    {"_KEYDOWN", "_KEYDOWN(code&)"},
    {"_MOUSEBUTTON", "_MOUSEBUTTON(buttonNumber)"},
    {"SIN", "SIN(radian_angle!)"},
    {"COS", "COS(radian_angle!)"},
    {"TAN", "TAN(radian_angle!)"},
    {"ATN", "ATN(tangent!)"},
    {"SQR", "SQR(value)"},
    {"LOG", "LOG(value)"},
    {"EXP", "EXP(numericExpression)"},
    {"ABS", "ABS(numericalValue)"},
    {"SGN", "SGN(value)"},
    {"INT", "INT(expression)"},
    {"FIX", "FIX(expression)"},
    {"CINT", "CINT(expression)"},
    {"CLNG", "CLNG(expression)"},
    {"CSNG", "CSNG(expression)"},
    {"CDBL", "CDBL(expression)"},
    {"_SHL", "_SHL(numericalVariable, numericalValue)"},
    {"_SHR", "_SHR(numericalVariable, numericalValue)"},
    {"_SETBIT", "_SETBIT(numericalVariable, numericalValue)"},
    {"_RESETBIT", "_RESETBIT(numericalVariable, numericalValue)"},
    {"_TOGGLEBIT", "_TOGGLEBIT(numericalVariable, numericalValue)"},
    {"_READBIT", "_READBIT(numericalVariable, numericalValue)"},
    {"_ROL", "_ROL(numericalVariable, numericalValue)"},
    {"_ROR", "_ROR(numericalVariable, numericalValue)"},
    {"_MIN", "_Min(value1, value2)"},
    {"_MAX", "_Max(value1, value2)"},
    {"_CLAMP", "_Clamp(value, minimum, maximum)"},
    {"_IIF", "_IIF(expression, truePart, falsePart)"},
    {"_ROUND", "_ROUND(number)"},
    {"_CEIL", "_CEIL(expression)"},
    {"_CAST", "_CAST(numericalType, numericalValue)"},
    {"_ATAN2", "_ATAN2(y, x)"},
    {"_ASIN", "_ASIN(sine_value!)"},
    {"_ACOS", "_ACOS(cosine_value!)"},
    {"_HYPOT", "_HYPOT(x, y)"},
    {"_SINH", "_SINH(value)"},
    {"_COSH", "_COSH(value)"},
    {"_TANH", "_TANH(value)"},
    {"_ASINH", "_ASINH(value)"},
    {"_ACOSH", "_ACOSH(value)"},
    {"_ATANH", "_ATANH(value)"},
    {"_D2R", "_D2R(angleInDegrees!)"},
    {"_D2G", "_D2G(angleInDegrees!)"},
    {"_R2D", "_R2D(angleInRadians!)"},
    {"_R2G", "_R2G(angleInRadians!)"},
    {"_G2D", "_G2D(gradient!)"},
    {"_G2R", "_G2R(gradient!)"},
    {"_ARCSEC", "_ARCSEC(value)"},
    {"_ARCCSC", "_ARCCSC(value)"},
    {"_ARCCOT", "_ARCCOT(value)"},
    {"_SECH", "_SECH(value)"},
    {"_CSCH", "_CSCH(value)"},
    {"_COTH", "_COTH(value)"},
    {"_SEC", "_SEC(value)"},
    {"_CSC", "_CSC(value)"},
    {"_COT", "_COT(value)"},
    {"_MEM", "_MEM(referenceVariable) or _MEM(offset, byteSize)"},
    {"_MEMNEW", "_MEMNEW(byteSize)"},
    {"_MEMEXISTS", "_MEMEXISTS(memBlock)"},
    {"_MEMGET", "_MEMGET(block, offset, type)"},
    {"MKI$", "MKI$(integerVariableOrLiteral%)"},
    {"MKL$", "MKL$(longVariableOrLiteral&)"},
    {"MKS$", "MKS$(singlePrecisionVariableOrLiteral!)"},
    {"MKD$", "MKD$(doublePrecisionVariableOrLiteral#)"},
    {"CVI", "CVI(stringData$)"},
    {"CVL", "CVL(stringData$)"},
    {"CVS", "CVS(stringData$)"},
    {"CVD", "CVD(stringData$)"},
    {"MKSMBF$", "MKSMBF$(value!)"},
    {"MKDMBF$", "MKDMBF$(value#)"},
    {"CVSMBF", "CVSMBF(stringData$)"},
    {"CVDMBF", "CVDMBF(stringData$)"},
    {"_MK$", "_MK$(numericalType, numericalValue)"},
    {"_CV", "_CV(numericalType, MKstringValue$)"},
    {"STR$", "STR$(number)"},
    {"LEN", "LEN(literalTextOrVariable$)"},
    {"LEFT$", "LEFT$(stringValue$, numberOfCharacters%)"},
    {"RIGHT$", "RIGHT$(stringValue$, numberOfCharacters%)"},
    {"MID$", "MID$(stringValue$, startPosition%[, bytes%])"},
    {"LTRIM$", "LTRIM$(text$)"},
    {"RTRIM$", "RTRIM$(text$)"},
    {"UCASE$", "UCASE$(text$)"},
    {"LCASE$", "LCASE$(text$)"},
    {"CHR$", "CHR$(code%)"},
    {"ASC", "ASC(text$[, position%])"},
    {"INSTR", "INSTR([start%,] baseString$, searchString$)"},
    {"_INSTRREV", "_INSTRREV([start%,] baseString$, searchString$)"},
    {"SPACE$", "SPACE$(count&)"},
    {"STRING$", "STRING$(count&, {character$ | ASCIIcode%})"},
    {"VAL", "VAL(stringValue$[, numericalType])"},
    {"HEX$", "HEX$(decimalNumber)"},
    {"OCT$", "OCT$(number)"},
    {"_BIN$", "_BIN$(number)"},
    {"_TOSTR$", "_TOSTR$(number[,digits])"},
    {"_TRIM$", "_TRIM$(text$)"},
    {"_STRCMP", "_STRCMP(string1$, string2$)"},
    {"_STRICMP", "_STRICMP(string1$, string2$)"},
    {"_BASE64ENCODE$", "_BASE64ENCODE$(stringToEncode$)"},
    {"_BASE64DECODE$", "_BASE64DECODE$(stringToDecode$)"},
    {"_CRC32", "_CRC32(dataString$)"},
    {"_INFLATE$", "_INFLATE$(stringToDecompress$[, originalSize&])"},
    {"_ADLER32", "_ADLER32(dataString$)"},
    {"_MD5$", "_MD5$(dataString$)"},
    {"_ENCODEURL$", "_ENCODEURL$(url$)"},
    {"_DECODEURL$", "_DECODEURL$(url$)"},
    {"PMAP", "PMAP(coordinate, function_number%)"},
    {"_RGB32", "_RGB32(red&, green&, blue&[, alpha&]) or _RGB32(intensity&[, alpha&])"},
    {NULL, NULL}};

const char *bi_reference(const char *name) {
    for (int i = 0; bi_refs[i].name; i++)
        if (!strcmp(bi_refs[i].name, name))
            return bi_refs[i].ref;
    return NULL;
}

const StmtDef *stmt_lookup(const char *kw, const char *next_kw) {
    const StmtDef *single = NULL;
    for (int t = 0; stmt_tables[t]; t++)
        for (const StmtDef *d = stmt_tables[t]; d->kw; d++) {
            if (strcmp(d->kw, kw))
                continue;
            if (d->kw2) {
                if (next_kw && !strcmp(d->kw2, next_kw))
                    return d;
            } else if (!single) {
                single = d;
            }
        }
    return single;
}

int kinds_min(const char *kinds) {
    int n = 0;
    for (const char *k = kinds; *k; k++)
        if (isupper((unsigned char)*k))
            n++;
    return n;
}

int kinds_max(const char *kinds) {
    return (int)strlen(kinds);
}
