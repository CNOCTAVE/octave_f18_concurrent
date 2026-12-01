# octave_f18_concurrent

An Octave package that runs arbitrary Octave functions through Fortran 2018
kernels.  The design exercises three F2018 features:

- `BIND(C)` — the Fortran kernels expose ISO C bindings, so Octave `.oct`
  files can call them directly, including passing a C function pointer back
  into Fortran via `c_funptr` / `c_f_procpointer`.
- `DO CONCURRENT` — the parallel loop construct expressing that all block
  iterations are independent.
- `LOCAL` / `LOCAL_INIT` — the F2018 locality clauses, used inside the
  generated element-wise kernels to give each iteration private scalars.
- `NumConcurrents` (default 2) — splits the input into that many contiguous
  column blocks; the outer `DO CONCURRENT` iterates over the blocks.

There are **no OpenMP source directives**.  Generated element-wise kernels
are compiled at runtime with GCC's loop auto-paralleliser
(`-ftree-parallelize-loops=N`, linked with `-lgomp`).  The callback kernel is
built serially by default because it re-enters the Octave interpreter; the
user is responsible for mutual exclusion in their function.

## Compiler requirement

GNU Fortran **16.2.1** is installed and already supports the F2018
`DO CONCURRENT`, `LOCAL`, `LOCAL_INIT`, `BIND(C)` and procedure-pointer
features (verified by compiling with `-std=f2018`), so **no extra compiler
installation is needed**.  Override `FC` in `src/Makefile` to use another
F2018 compiler.

## Build

From Octave:

```octave
cd /path/to/octave_f18_concurrent
build
```

or directly from a shell:

```bash
make -C src
```

This compiles `src/f18_callback.f18` and builds `inst/__f18_user__.oct` and
`inst/__f18_callback__.oct`.  Since gfortran does not recognise the `.f18`
extension, `src/Makefile` forces free-form Fortran with `-x f95` (the
language level itself is set by `-std=f2018`).

## Usage

`fun` is any Octave function handle (or function name string).  There are no
built-in operations and no extra operation parameters — just pass a function.

```octave
x = linspace (0, pi, 1e6);
y = f18_parallel (@sin, x);

% Anonymous expression -> generated F2018 kernel
y = f18_parallel (@(x) x.^2 .* exp (-x), x, "NumConcurrents", 8);

% Matrix-oriented function through the callback path
A = reshape (1:6, 2, 3);
y = f18_parallel (@(M) M + size(M,2), A);
```

Dispatch works as follows:

1. An anonymous element-wise expression is translated to Fortran, compiled
   on demand (cached under `tempdir/octave_f18_concurrent`) and executed by
   a generated F2018 `DO CONCURRENT` kernel via `inst/__f18_user__.oct`
   (`dlopen`).  The kernel uses `LOCAL` / `LOCAL_INIT` for private scalars.
2. Any other function handle (named `.m` functions, handles with loops or
   branches, unsupported expressions) is passed **into** the Fortran 2018
   kernel through a BIND(C) callback: `c_funptr` / `c_f_procpointer` on the
   Fortran side, `octave::feval` on the C++ side.  The data is split into
   contiguous **column blocks**, and each block is handed to Octave as a
   matrix with its own shape — so matrix-oriented functions work.  **No
   mutex is used**: the user must guarantee that their function is safe for
   concurrent use.  The kernel is built serially by default for reproducible
   results; override `SERIAL_FFLAGS` to enable GCC auto-parallelisation.
   Results are always `double`.

The anonymous function must use `x` as its single argument name.  The
translator supports numeric literals, `pi`, `inf`, `eps`, `+ - * / ^`, their
element-wise forms `.+ .- .* ./ .^`, and common math intrinsics (`sin`,
`cos`, `tan`, `exp`, `log`, `sqrt`, `abs`, `min`, `max`, `mod`, `floor`,
`ceil`, ...).  Use the callback path for anything else.

The only name/value option is `NumConcurrents` (also accepted as
`num_concurrents`, case-insensitive).

On the callback path, each block computes `f(block)` into its own state
column and writes only its own slice of `y`.  Blocks never read or write
each other's state, so the result is correct and identical for **any**
`NumConcurrents` value.

```octave
x = [1 4 9 16];
f18_parallel (@sqrt, x, "NumConcurrents", 2)   % [1 2 3 4]
f18_parallel (@sqrt, x, "NumConcurrents", 16)  % [1 2 3 4]
```

Blocks are taken as contiguous column groups, so matrices and N-D arrays
work as well as vectors.

## Tests

```octave
build
test inst/f18_parallel        % embedded %!tests
run  tests/test_f18_parallel  % standalone tests + timing demo
run  tests/perf_matmul        % 1000x1000 matrix multiply benchmark (nc=16)
```

`tests/perf_matmul.m` compares a 1000x1000 product done by Octave's built-in
`A*B` against the same total FLOPs routed through `f18_parallel` with
`NumConcurrents=16` (each column block of `A'` is passed to `@(M) B'*M` through
the BIND(C) callback).  It reports the best-of-three timings and their ratio.

## Documentation

Check out document: [octave_f18_concurrent Document](https://cnoctave.github.io/octave_f18_concurrent/index.html)

## How to translate octave_f18_concurrent Document into another language
In ./docs directory, index.html is zh-CN simplified Chinese document.
For example, if you want to translate document into English.
1. Copy index.html as another document with different language code as filename,
   for example, en-US.html.
2. Translate en-US.html into English.
3. Add dropdown like the picture below to every *.html.
   For example, add dropdown "en-US English".
   ![the dropdown looking](./docs/translate_dropdown.png)
   The code for adding dropdown is like the picture below.
   ![the dropdown code](./docs/translate_dropdown_code.png)
4. PR to octave_f18_concurrent.
