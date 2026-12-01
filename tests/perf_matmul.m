## Performance test: 1000x1000 matrix multiplication.
##
## Compares Octave's built-in A*B with the same total FLOPs executed through
## f18_parallel with NumConcurrents = 16.  The callback maps each column
## block of A' through Bt*M, so 16 products of (1000x1000)*(1000x63) are
## performed -- about the same number of multiply-adds as the single
## (1000x1000)*(1000x1000) product.
##
## Run after build:  octave tests/perf_matmul.m

root = fileparts (fileparts (mfilename ("fullpath")));
addpath (fullfile (root, "inst"));

n = 1000;
nc = 16;
ntrials = 3;

printf ("Matrix size: %dx%d, NumConcurrents: %d, trials: %d\n", n, n, nc, ntrials);

A = rand (n, n);
B = rand (n, n);
At = A';                      % precompute so timing covers only the map
Bt = B';
f = @(M) Bt * M;              % handles with 'M' as argument use the callback path

t_oct = zeros (ntrials, 1);
t_f18 = zeros (ntrials, 1);

for k = 1:ntrials
  tic ();
  C_ref = A * B;
  t_oct(k) = toc ();

  tic ();
  C_par = f18_parallel (f, At, "NumConcurrents", nc);
  t_f18(k) = toc ();
endfor

best_oct = min (t_oct);
best_f18 = min (t_f18);

printf ("\nOctave built-in A*B      : %.4f s  (best of %d)\n", best_oct, ntrials);
printf ("f18_parallel (nc=%-2d)   : %.4f s  (best of %d)\n", nc, best_f18, ntrials);
printf ("ratio (f18 / Octave)     : %.2fx\n", best_f18 / best_oct);

## Sanity check (outside timing): each block is independent, so C_par is
## the transpose of A*B.
rel = norm (C_par' - C_ref, "fro") / norm (C_ref, "fro");
printf ("relative result error    : %.3e\n", rel);
