## -*- texinfo -*-
## @deftypefn  {} {@var{y} =} f18_parallel (@var{fun}, @var{x})
## @deftypefnx {} {@var{y} =} f18_parallel (@var{fun}, @var{x}, @var{name}, @var{value}, @dots{})
## Apply an arbitrary Octave function using Fortran 2018 @code{DO CONCURRENT}
## kernels and ISO C binding.
##
## @code{f18_parallel} applies @var{fun} to the real numeric array @var{x}
## and returns @var{y} with the same shape.  @var{fun} is an Octave function
## handle (including anonymous functions and handles to @code{.m} files) or
## a function name string.  There are no built-in operations and no extra
## numeric parameters: any function can be used.
##
## Two dispatch paths are used, in order:
## @enumerate
## @item An anonymous element-wise expression such as @code{@@(x) x.^2+sin(x)}
## is translated to Fortran, compiled on demand (cached in @code{tempdir}),
## and executed by a generated F2018 @code{DO CONCURRENT} kernel.
## @item Any other function handle is passed into the Fortran 2018 kernel
## through an ISO C callback (@code{c_funptr} / @code{c_f_procpointer}).
## The data is split into contiguous column blocks and each block is sent
## to Octave as a @emph{matrix} with its own shape, so matrix-oriented
## functions work.  Each block owns a private state column and writes only
## its own slice of the output, so the result is correct and identical for
## any @code{NumConcurrents}.  No mutex is used: the user must guarantee
## that their function is safe for concurrent use.  The kernel is built
## serially by default for reproducible results.
## @end enumerate
##
## The only name/value option is:
##
## @table @code
## @item NumConcurrents
## Positive integer (default 2).  The input is split into this many
## contiguous column blocks; the outer @code{DO CONCURRENT} iterates over
## the blocks.
## @end table
##
## Examples:
##
## @example
## x = linspace (0, pi, 1e6);
## y = f18_parallel (@@sin, x);
##
## % An anonymous expression is compiled to a F2018 kernel
## y = f18_parallel (@@(x) x.^2 .* exp (-x), x, "NumConcurrents", 8);
##
## % A matrix-oriented function through the callback path
## A = reshape (1:6, 2, 3);
## y = f18_parallel (@@(M) M + size(M,2), A);
## @end example
## @end deftypefn

function y = f18_parallel (fun, x, varargin)

  if (nargin < 2)
    print_usage ();
  endif

  ## Default for the only name/value option.
  num_concurrents = 2;

  ## Parse name/value pairs manually (simple and dependency free).
  i = 1;
  while (i <= numel (varargin))
    key = varargin{i};
    if (i == numel (varargin))
      error ("f18_parallel: option '%s' has no value", key);
    endif
    val = varargin{i+1};
    switch (lower (key))
      case "numconcurrents"
        if (! (isnumeric (val) && isscalar (val) && isreal (val) ...
               && val == fix (val) && val >= 1))
          error ("f18_parallel: NumConcurrents must be a positive integer");
        endif
        num_concurrents = val;
      otherwise
        error ("f18_parallel: unknown option '%s'", key);
    endswitch
    i += 2;
  endwhile

  if (ischar (fun))
    fun = str2func (fun);
  endif
  if (! is_function_handle (fun))
    error ("f18_parallel: FUN must be a function handle or function name");
  endif

  ## Anonymous expressions become generated F2018 kernels; everything else
  ## goes through the BIND(C) callback into the Fortran kernel.
  libpath = f18_make_kernel (fun);
  if (! isempty (libpath))
    y = __f18_user__ (libpath, x, num_concurrents);
  else
    y = __f18_callback__ (fun, x, num_concurrents);
  endif

endfunction


%!test
%! % Anonymous expression -> runtime-generated F2018 kernel.
%! x = [1 2 3 4];
%! assert (f18_parallel (@(x) x.^2, x), [1 4 9 16]);
%! assert (f18_parallel (@sin, [0 pi/2]), [0 1], 1e-14);

%!test
%! % Shape preservation and empty input.
%! x = reshape (1:6, 2, 3);
%! assert (f18_parallel (@(x) x.^2, x), x.^2);
%! assert (isempty (f18_parallel (@sin, [])));

%!test
%! % Any number of blocks gives the same result on a generated kernel.
%! x = linspace (-3, 3, 101);
%! ref = f18_parallel (@(x) 2*x.^2 - x + 4, x, "NumConcurrents", 1);
%! for nc = [2 3 7 100 200]
%!   assert (f18_parallel (@(x) 2*x.^2 - x + 4, x, ...
%!                         "NumConcurrents", nc), ref);
%! endfor

%!test
%! % Callback path: results are correct for any number of blocks.
%! x = [1 4 9 16];
%! for nc = [1 2 3 5 16]
%!   assert (f18_parallel (@sqrt, x, "NumConcurrents", nc), [1 2 3 4]);
%! endfor

%!test
%! % Matrix function: each column block is a matrix with its own shape.
%! A = reshape (1:6, 2, 3);
%! assert (f18_parallel (@(M) M + size(M,2), A, ...
%!                       "NumConcurrents", 2), [3 5 6; 4 6 7]);

%!test
%! % A shape-invariant matrix function is correct for any block count.
%! A = reshape (1:6, 2, 3);
%! for nc = [1 2 3 5]
%!   assert (f18_parallel (@(M) 2*M, A, ...
%!                         "NumConcurrents", nc), 2*A);
%! endfor

%!error f18_parallel ("no_such_fun", [1 2]);
%!error <FUN must be> f18_parallel (42, [1 2]);
%!error <NumConcurrents must be a positive integer> f18_parallel (@sin, [1], "NumConcurrents", 0);
