// The Asyncify mechanism of host-driven execution (platform.h section 9,
// docs/adr/1064-*.md; the C half is ctx.c). make TARGET=wasm WASM=asyncify
// links it with -sASYNCIFY and the ASYNCIFY_ONLY list qbooster writes for the
// program (qbooster --asyncify-list): only the functions that can be on the
// program's stack at a yield are instrumented.
//
// The host stays an ordinary call stack. qbrt_plat_ctx_resume runs the
// program on top of it, on the program's own stack (ctx.c), until the
// program returns, throws from qbrt_plat_ctx_exit, or yields:
// qbrt_plat_ctx_yield starts an Asyncify unwind, which saves the
// instrumented frames into the unwind buffer and returns to
// qbrt_plat_ctx_resume, which stops it and returns to the host. The next
// resume rewinds those frames from the buffer, and the yield, called again
// while rewinding, stops the rewind and returns into the program. Only the
// program's frames are ever unwound, so the host needs no instrumentation and
// Emscripten's own Asyncify state is never used.
addToLibrary({
  $qbrtCtx: {
    lo: 0, hi: 0, sp: 0, unwind: 0, unwindBytes: 0,
    started: false, ended: false,
    state: 0,     // 0 running, 1 unwinding, 2 rewinding
    exitToken: { qbrtExit: true },
  },

  qbrt_em_ctx_setup__deps: ['$qbrtCtx'],
  qbrt_em_ctx_setup: (lo, hi, unwind, unwindBytes) => {
    qbrtCtx.lo = lo;
    qbrtCtx.hi = hi;
    qbrtCtx.unwind = unwind;
    qbrtCtx.unwindBytes = unwindBytes;
  },

  // The asyncify data structure: the current and end positions of the
  // buffer, which follows them.
  $qbrtUnwindData__deps: ['$qbrtCtx'],
  $qbrtUnwindData: () => {
    var d = qbrtCtx.unwind;
    {{{ makeSetValue('d', 0, 'd + 8', 'i32') }}};
    {{{ makeSetValue('d', 4, 'd + qbrtCtx.unwindBytes', 'i32') }}};
    return d;
  },

  qbrt_plat_ctx_resume__deps: ['$qbrtCtx', '$qbrtUnwindData', '$stackSave', '$stackRestore',
    'emscripten_stack_get_base', 'emscripten_stack_get_end', 'emscripten_stack_set_limits',
    'qbrt_em_program'],
  qbrt_plat_ctx_resume: () => {
    var c = qbrtCtx;
    if (c.ended)
      return 1;
    var sp = stackSave(), base = _emscripten_stack_get_base(), end = _emscripten_stack_get_end();
    _emscripten_stack_set_limits(c.hi, c.lo);
    if (c.started) {
      stackRestore(c.sp);
      c.state = 2;
      _asyncify_start_rewind(c.unwind);
    } else {
      c.started = true;
      stackRestore(c.hi);
    }
    try {
      _qbrt_em_program();
      if (c.state === 1) {
        _asyncify_stop_unwind();
        c.state = 0;
      } else {
        c.ended = true;
      }
    } catch (e) {
      c.ended = true;
      if (e !== c.exitToken)
        throw e;
    } finally {
      _emscripten_stack_set_limits(base, end);
      stackRestore(sp);
    }
    return c.ended ? 1 : 0;
  },

  // _asyncify_* are the exports the Asyncify pass adds (as libasync.js uses them)
  qbrt_plat_ctx_yield__deps: ['$qbrtCtx', '$qbrtUnwindData', '$stackSave'],
  qbrt_plat_ctx_yield: () => {
    var c = qbrtCtx;
    if (c.state === 2) {
      _asyncify_stop_rewind();
      c.state = 0;
      return;
    }
    c.sp = stackSave();
    c.state = 1;
    _asyncify_start_unwind(qbrtUnwindData());
  },

  qbrt_plat_ctx_exit__deps: ['$qbrtCtx'],
  qbrt_plat_ctx_exit: () => {
    throw qbrtCtx.exitToken;
  },
});
