# ADR-1822: The address of an array element is taken after the last FUNCTION call of its statement

- **Status:** Accepted
- **Date:** 2026-12-29
- **Related:** issues #822, #797, #807, #129; ADR-0008, ADR-0011, ADR-1129

## Context

A statement can hold the address of an array element while a FUNCTION in the same statement resizes or erases the array: `a(5) = f(1)`, `a(f(1)) = 5`, `SWAP a(1), a(f(2))`, `MID$(s(1), f(2)) = "x"`, `GET #1, f(1), a(5)`. The memory behind the address is then freed, and the statement reads or writes it. ADR-0008 keeps the element of an argument alive until the statement ends; it does not cover the target of a statement.

What happened depended on the C compiler. C leaves the order of a call's arguments, and of the two sides of `=`, open: gcc on x86-64 evaluates arguments from right to left, clang from left to right. `a(5) = f(1)` was wrong under both.

qb64pe has the same defect. Its order is fixed by its C++ and g++ (ADR-1129), and the address is sometimes taken before the call and sometimes after it. Where it is taken before, qb64pe reads or writes freed memory: a store is lost, a string holds something else, or the program ends. Which of these happens can change from run to run.

## Decision

- The subscripts and operands of a statement are evaluated in qb64pe's order. The address of an element is taken from its array after the last call, and nothing is evaluated after that. The element is therefore the one of the array *as it is then*.
- A subscript that calls a FUNCTION is **held**: its value is checked against the array's bounds and stored in a temporary (`qbtN`, an `int64_t`). When the address is taken it is checked again (`qbrt_arr_has`): if the array no longer has the element, the statement raises error 9 and stores nothing. qb64pe writes behind the array there.
- A value that calls a FUNCTION is stored in a temporary before the address of its target is taken.
- As in qb64pe, a check uses the number of elements from before the call and the lower bound from after it, so `a(f(401))` is error 9 also when `f` makes the array large enough.
- A statement that qb64pe evaluates twice is evaluated twice (`PUT` of a string, `PALETTE USING`, `_MEM` of an element, the array of the graphics `GET` and `PUT`; the block of `_MEMGET` and `_MEMPUT` six times). `elem_ref_order` lists the order of every form.
- `INPUT #` stores each STRING * n target before it reads the next field (part of #688). The store at the end of the statement went into the old memory when a later subscript resized the array, and left the first field in a variable that is a target twice.
- A `_MEM` is assigned as one value: the value first, then the address. `SWAP` of whole records takes the first operand first, every other `SWAP` the second.
- An argument of a SUB or FUNCTION keeps the rule of ADR-0008: its address is taken in its turn, from right to left, and the memory stays until the statement ends.
- In the emitter this is `hold_open`, `hold_close` and `emit_store_late` (`compiler/src/emit.c`). A statement with its own emit hook names its parts in qb64pe's order with `ex_hold` (`compiler/src/ext.h`).

## Consequences

- The generated C does not depend on the C compiler's order for these statements when a FUNCTION of the program is called in them, so the browser build (clang) and the native build (gcc) print the same. A builtin with state (`RND`, `INKEY$`) in several operands of `MID$`, `SWAP`, `LSET`, `GET`, `PUT` and the others with their own hook is not held: it cannot resize an array, but its order is still the C compiler's (#825).
- A program without a FUNCTION call in a subscript, operand or value of such a statement pays nothing: its C is the same as before. This was checked by translating the conformance cases, the apps, and SSS with its tools and tests before and after: apart from the new cases, 7 conformance cases changed, 2 of them only by the store of `INPUT #` into a STRING * n target, and no app. A statement with such a call pays one comparison for each subscript. SSS has 38 of them, all `array(k) = FUNCTION(...)`, most of them in the reading of the keys.
- Where qb64pe uses freed memory, qbooster gives the result that qb64pe gives when the call is written before the statement. The differences to that are the ones that follow from the order: what was read before the call keeps its value.
- Statements that take no element's address (`PSET`, `LINE`, `CIRCLE`, `LOCATE`, `COLOR`, `SEEK`, `OPEN` and others with their own hook) still leave the order of their operands to the C compiler. They do not touch freed memory; the order is a separate defect (#825).

## Evidence

- `conformance/elem_ref_num`, `elem_ref_str`, `elem_ref_whole`, `elem_ref_stmt`: each form with a FUNCTION that gives the array more elements, fewer, or new ones. They hold only forms whose output is the same in qb64pe when freed memory is overwritten (`MALLOC_PERTURB_`).
- `conformance/elem_ref_order`, `elem_ref_input`, `elem_ref_wave`, `elem_ref_cond` (conditions, loops and operators): the order of evaluation of every form. `input_fixstr_targets`: `INPUT #` into STRING * n targets. Keyboard `INPUT` evaluates the subscripts of each target once, in turn, before it reads; a number in a TYPE element had them evaluated again by each store.
- `runtime/tests/host/elem_address_last`, `elem_address_gfx`, `elem_address_mem`, `elem_address_input`, `elem_address_cond`: the forms in which qb64pe uses freed memory, which cannot be blessed. CI runs them under AddressSanitizer and UndefinedBehaviorSanitizer; the C of the compiler before this change fails there with a heap-use-after-free. The expected output of the first three was compared with qb64pe running the same statements with the calls written before them; that of the other two is `elem_ref_input`'s and `elem_ref_cond`'s where the array keeps its elements.
