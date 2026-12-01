## Standalone test / demo for octave_f18_concurrent.
## Run after build:  octave tests/test_f18_parallel.m

root = fileparts (fileparts (mfilename ("fullpath")));
addpath (fullfile (root, "inst"));

printf ("--- correctness (generated F2018 kernels) ---\n");
x = [1 2 3 4];
assert (f18_parallel (@(x) x.^2, x), [1 4 9 16]);
assert (f18_parallel (@(x) 2*x + 1, x), [3 5 7 9]);
assert (f18_parallel (@(x) sin(x), [0 pi/2]), [0 1], 1e-14);
assert (f18_parallel (@(x) cos(x), [0 pi/2]), [1 0], 1e-14);
assert (f18_parallel (@(x) exp(x), [0 1]), [1 exp(1)], 1e-13);
assert (f18_parallel (@(x) abs(x), [-1 2 -3]), [1 2 3]);
printf ("correctness: OK\n");

printf ("--- block splitting (NumConcurrents) ---\n");
x = linspace (-3, 3, 101);
f = @(x) 2*x.^2 - x + 4;
ref = f18_parallel (f, x, "NumConcurrents", 1);
for nc = [2 3 7 100 200]
  assert (f18_parallel (f, x, "NumConcurrents", nc), ref);
endfor
printf ("block splitting: OK (default NumConcurrents = 2)\n");

printf ("--- arbitrary Octave functions (callback path) ---\n");
x = [-2 0 3];
assert (f18_parallel (@(t) t > 0, x), [0 0 1]);   % results are double
assert (f18_parallel (@sqrt, [1 4 9]), [1 2 3]);
printf ("arbitrary functions: OK\n");

printf ("--- callback results independent of NumConcurrents ---\n");
x = [1 4 9 16];
for nc = [1 2 3 5 16]
  assert (f18_parallel (@sqrt, x, "NumConcurrents", nc), [1 2 3 4]);
endfor
A = reshape (1:6, 2, 3);
assert (f18_parallel (@(M) M + size(M,2), A, ...
                      "NumConcurrents", 2), [3 5 6; 4 6 7]);  % block shape is passed
for nc = [1 2 3 5]
  assert (f18_parallel (@(M) 2*M, A, "NumConcurrents", nc), 2*A);
endfor
printf ("callback block independence: OK\n");

printf ("--- shape preservation ---\n");
x = reshape (1:12, 3, 4);
y = f18_parallel (@(x) x.^2, x);
assert (isequal (size (y), size (x)));
assert (isequal (y, x.^2));
printf ("shape preservation: OK\n");

printf ("--- timing (NumConcurrents, generated kernel) ---\n");
x = linspace (0, 20, 2e6);
for nc = [1 2 4 8]
  t = tic ();
  f18_parallel (@(x) sin (x), x, "NumConcurrents", nc);
  printf ("  NumConcurrents=%-3d : %.4f s\n", nc, toc (t));
endfor

printf ("ALL TESTS PASSED\n");
