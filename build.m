## Build the octave_f18_concurrent package in place.
##
## This compiles the Fortran 2018 kernels and the Octave oct-file bridge,
## then adds the inst/ directory to the current Octave path.
##
## Usage:
##   build

function build ()
  root = fileparts (mfilename ("fullpath"));
  src  = fullfile (root, "src");
  inst = fullfile (root, "inst");

  status = system (sprintf ('make -C "%s"', src));
  if (status != 0)
    error ("octave_f18_concurrent: build failed (see make output above)");
  endif

  if (! any (strcmp (inst, strsplit (path, pathsep))))
    addpath (inst);
  endif

  disp ("octave_f18_concurrent: build complete; inst/ added to path.");
endfunction
