# Build the Fortran 2018 kernels used by f18_parallel.
#
# There are no OpenMP source directives.  Generated element-wise kernels
# (built at runtime by f18_make_kernel.m) are compiled with GCC's loop
# auto-paralleliser; the callback kernel is built serially by default.

FC            = gfortran
# Used for runtime-generated kernels (see inst/private/f18_make_kernel.m).
PARALLEL_FLAGS = -std=f2018 -O2 -fPIC -ftree-parallelize-loops=4
# The callback kernel re-enters the Octave interpreter, which is not
# thread-safe; the user guarantees mutual exclusion in their function.
SERIAL_FFLAGS = -std=f2018 -O2 -fPIC
MKOCTFILE     = mkoctfile
OCTFILES      = ../inst/__f18_user__.oct ../inst/__f18_callback__.oct

.PHONY: all clean

all: $(OCTFILES)

# gfortran does not know the .f18 extension, so force free-form Fortran
# source with -x f95 (the language standard itself is set by -std=f2018).
f18_callback.o: f18_callback.f18
	$(FC) $(SERIAL_FFLAGS) -x f95 -c $< -o $@

../inst/__f18_user__.oct: __f18_user__.cc
	$(MKOCTFILE) $< -ldl -o $@

../inst/__f18_callback__.oct: __f18_callback__.cc f18_callback.o
	$(MKOCTFILE) $< f18_callback.o -o $@

clean:
	rm -f f18_callback.o $(OCTFILES) *.mod
