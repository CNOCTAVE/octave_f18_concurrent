## -*- texinfo -*-
## @deftypefn {} {@var{libpath} =} f18_make_kernel (@var{fun})
## Try to turn an anonymous Octave function handle into a compiled
## Fortran 2018 kernel.  Returns the shared-library path on success and the
## empty string when the handle cannot be translated (the caller then falls
## back to plain Octave evaluation).
## @end deftypefn

function libpath = f18_make_kernel (fun)

  libpath = "";

  if (! is_function_handle (fun))
    return;
  endif

  src = func2str (fun);
  if (! strncmp (src, "@(", 2))
    return;                      % named handle: no expression to translate
  endif

  close = find (src == ")", 1);
  if (isempty (close))
    return;
  endif

  args = strtrim (src(3:close-1));
  if (! strcmp (args, "x"))      % only single-variable x is supported
    return;
  endif

  body = strtrim (src(close+1:end));
  if (isempty (body))
    return;
  endif

  [fexpr, ok, why] = f18_expr_to_fortran (body);
  if (! ok)
    return;
  endif

  cachedir = fullfile (tempdir, "octave_f18_concurrent");
  if (! exist (cachedir, "dir"))
    [status, msg] = mkdir (cachedir);
    if (status != 1)
      warning ("f18_parallel: cannot create kernel cache: %s", msg);
      return;
    endif
  endif

  % Prefix the key so caches from the old (use_locality) ABI are not reused.
  key = ["v2_" f18_hash(fexpr)];
  libpath = fullfile (cachedir, ["f18_user_" key ".so"]);
  if (exist (libpath, "file"))
    return;                      % already compiled
  endif

  srcfile = fullfile (cachedir, ["f18_user_" key ".f18"]);

  lines = {
    "subroutine f18_user_kernel(x,y,n,num_concurrents) bind(c,name=""f18_user_kernel"")"
    "  use, intrinsic :: iso_c_binding, only : c_int, c_double"
    "  implicit none"
    "  integer(c_int), value :: n, num_concurrents"
    "  real(c_double), intent(in)  :: x(n)"
    "  real(c_double), intent(out) :: y(n)"
    "  integer :: nc, chunk, blk, lo, hi, i"
    "  real(c_double) :: t, acc"
    "  nc = max(1, num_concurrents)"
    "  chunk = (int(n) + nc - 1) / nc"
    "  if (chunk <= 0) return"
    "  do concurrent (blk = 1:nc) local(lo, hi, i, t) local_init(acc)"
    "    lo = (blk-1)*chunk + 1"
    "    hi = min(blk*chunk, n)"
    "    do i = lo, hi"
    "      acc = 0.0_c_double"
    "      t   = x(i)"
    "      acc = @@EXPR@@"
    "      y(i) = acc"
    "    end do"
    "  end do"
    "end subroutine f18_user_kernel"
  };
  source = strrep (strjoin (lines, "\n"), "@@EXPR@@", fexpr);

  fid = fopen (srcfile, "w");
  if (fid < 0)
    warning ("f18_parallel: cannot write generated kernel %s", srcfile);
    libpath = "";
    return;
  endif
  fputs (fid, source);
  fclose (fid);

  cmd = sprintf ('gfortran -std=f2018 -O2 -fPIC -x f95 -ftree-parallelize-loops=4 -shared "%s" -o "%s" 2>&1', srcfile, libpath);
  [status, msg] = system (cmd);
  if (status != 0)
    warning ("f18_parallel: compiling generated kernel failed: %s", msg);
    delete (srcfile);
    libpath = "";
    return;
  endif

endfunction


## Polynomial hash used as a stable cache key for the expression.
## Kept below 2^53 so all intermediate values are exact in double precision.
function h = f18_hash (s)
  h = 0;
  prime = 1000000007;
  for k = 1:numel (s)
    h = mod (h * 131 + double (s(k)), prime);
  endfor
  h = sprintf ("%09d", h);
endfunction
