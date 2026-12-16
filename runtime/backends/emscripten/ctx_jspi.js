// The JSPI mechanism of host-driven execution (platform.h section 9,
// docs/adr/1064-*.md; the C half is ctx.c). make TARGET=wasm WASM=jspi links it
// with -sJSPI and main and qbrt_em_program as promising exports.
//
// The host (qbrt_host_step, under main or a JS caller) and the program run on
// two JSPI stacks. qbrt_plat_ctx_resume suspends the host's stack and starts
// or wakes the program's; qbrt_plat_ctx_yield suspends the program's and
// wakes the host's. Exactly one of them runs at a time. Both share the wasm
// stack pointer, so each switch also moves it (and the stack limits) between
// the host's stack and the program's own (ctx.c). qbrt_plat_ctx_exit throws,
// which ends the program's stack where it is; its promise then rejects with
// that value and the host is woken with "ended".
addToLibrary({
  $qbrtCtx: {
    lo: 0, hi: 0, sp: 0, started: false, ended: false,
    host: null,   // the suspended host: its stack pointer, limits and promise
    wake: null,   // resolves the suspended program's yield
    exitToken: { qbrtExit: true },
  },

  qbrt_em_ctx_setup__deps: ['$qbrtCtx'],
  qbrt_em_ctx_setup: (lo, hi, unwind, unwindBytes) => {
    qbrtCtx.lo = lo;
    qbrtCtx.hi = hi;
  },

  $qbrtToHost__deps: ['$qbrtCtx', '$stackRestore', 'emscripten_stack_set_limits'],
  $qbrtToHost: (settle, value) => {
    var h = qbrtCtx.host;
    qbrtCtx.host = null;
    _emscripten_stack_set_limits(h.base, h.end);
    stackRestore(h.sp);
    h[settle](value);
  },

  qbrt_plat_ctx_resume__async: true,
  qbrt_plat_ctx_resume__deps: ['$qbrtCtx', '$qbrtToHost', '$stackSave', '$stackRestore',
    'emscripten_stack_get_base', 'emscripten_stack_get_end', 'emscripten_stack_set_limits',
    'qbrt_em_program'],
  qbrt_plat_ctx_resume: () => new Promise((resolve, reject) => {
    var c = qbrtCtx;
    if (c.ended) {
      resolve(1);
      return;
    }
    c.host = { sp: stackSave(), base: _emscripten_stack_get_base(), end: _emscripten_stack_get_end(),
               resolve, reject };
    _emscripten_stack_set_limits(c.hi, c.lo);
    if (c.started) {
      stackRestore(c.sp);
      var wake = c.wake;
      c.wake = null;
      wake();
      return;
    }
    c.started = true;
    stackRestore(c.hi);
    _qbrt_em_program().then(() => {
      c.ended = true;
      qbrtToHost('resolve', 1);
    }, (e) => {
      c.ended = true;
      qbrtToHost(e === c.exitToken ? 'resolve' : 'reject', e === c.exitToken ? 1 : e);
    });
  }),

  qbrt_plat_ctx_yield__async: true,
  qbrt_plat_ctx_yield__deps: ['$qbrtCtx', '$qbrtToHost', '$stackSave'],
  qbrt_plat_ctx_yield: () => new Promise((resolve) => {
    qbrtCtx.wake = resolve;
    qbrtCtx.sp = stackSave();
    qbrtToHost('resolve', 0);
  }),

  qbrt_plat_ctx_exit__deps: ['$qbrtCtx'],
  qbrt_plat_ctx_exit: () => {
    throw qbrtCtx.exitToken;
  },
});
