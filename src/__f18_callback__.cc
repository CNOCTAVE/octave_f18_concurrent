// __f18_callback__.cc -- MATRIX-block bridge between Octave and the
// Fortran 2018 callback kernel.
//
// Each block is handed to the Octave function as a real matrix (NDArray)
// with its own shape, so matrix-oriented Octave functions work.  There is
// NO mutex: the user is responsible for making their function safe for
// concurrent use.  f18_callback.f18 is built serially by default so the
// default results are reproducible.
//
// The function handle is stored in an octave_value; a plain C callback
// evaluates it with octave::feval and copies the matrix result back.

#include <octave/oct.h>
#include <octave/parse.h>

#include <algorithm>
#include <exception>
#include <string>

extern "C" void f18_callback_map (const double* x, double* y, int n,
                                  int rows, int cols, int num_concurrents,
                                  void (*cb) (const double*, double*,
                                              int, int, int));

static octave_value* user_function = nullptr;
static std::string callback_error;

extern "C" void f18_octave_callback (const double* xin, double* yout,
                                     int m, int rows, int ncols)
{
  try
    {
      NDArray block (dim_vector (rows, ncols));
      std::copy (xin, xin + m, block.fortran_vec ());

      octave_value_list args (1);
      args(0) = block;
      octave_value_list out = octave::feval (*user_function, args, 1);

      if (out.length () < 1 || out(0).numel () != m)
        {
          callback_error = "user function result must have the same number of elements as its input";
          return;
        }

      NDArray result = out(0).array_value ();
      std::copy (result.fortran_vec (), result.fortran_vec () + m, yout);
    }
  catch (const std::exception& e)
    {
      callback_error = e.what ();
    }
  catch (...)
    {
      callback_error = "unknown error while evaluating the user function";
    }
}

DEFUN_DLD (__f18_callback__, args, ,
  "-*- texinfo -*-\n\
@deftypefn {} {@var{y} =} __f18_callback__ (@var{fun}, @var{x}, @var{num_concurrents})\n\
Internal bridge that evaluates an Octave function handle on matrix blocks\n\
from a Fortran 2018 kernel through a BIND(C) callback.\n\
@end deftypefn")
{
  octave_value_list retval;

  if (args.length () != 3)
    error ("__f18_callback__: exactly 3 arguments are required");

  if (! args(0).is_function_handle ())
    error ("__f18_callback__: FUN must be a function handle");

  if (! args(1).isnumeric () || ! args(1).isreal () || args(1).issparse ())
    error ("__f18_callback__: X must be a full, real numeric array");

  NDArray x = args(1).array_value ();
  const octave_idx_type n = x.numel ();
  NDArray y (x.dims ());

  if (! user_function)
    user_function = new octave_value ();
  *user_function = args(0);

  if (n > 0)
    {
      callback_error.clear ();

      const int nrows = static_cast<int> (x.rows ());
      const int ncols = static_cast<int> (n / nrows);

      f18_callback_map (x.fortran_vec (), y.fortran_vec (),
                        static_cast<int> (n), nrows, ncols,
                        static_cast<int> (args(2).int_value ()),
                        &f18_octave_callback);

      if (! callback_error.empty ())
        {
          std::string msg = callback_error;
          callback_error.clear ();
          error ("__f18_callback__: %s", msg.c_str ());
        }
    }

  retval(0) = y;
  return retval;
}
