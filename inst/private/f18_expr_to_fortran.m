## -*- texinfo -*-
## @deftypefn {} {[@var{fexpr}, @var{ok}, @var{why}] =} f18_expr_to_fortran (@var{src})
## Translate a simple element-wise Octave expression into a Fortran
## expression.  Returns ok=false with a reason when the expression uses
## constructs this translator does not support (the caller then falls back
## to plain Octave evaluation).
## @end deftypefn

function [fexpr, ok, why] = f18_expr_to_fortran (src)

  fexpr = "";
  ok = false;
  why = "";
  out = "";
  i = 1;
  n = numel (src);

  while (i <= n)
    ch = src(i);

    if (isspace (ch))
      i++;
      continue;
    endif

    ## Numeric literal (digits, decimal point, exponent).  Reject complex.
    if (isstrprop (ch, "digit") || ...
        (ch == "." && i < n && isstrprop (src(i+1), "digit")))
      [tok, i] = read_number (src, i);
      if (isempty (tok))
        why = "complex literals are not supported";
        return;
      endif
      out = [out " " tok];
      continue;
    endif

    ## Identifier.
    if (isstrprop (ch, "alpha") || ch == "_")
      [tok, i] = read_ident (src, i);
      [mapped, good] = map_ident (tok);
      if (! good)
        why = sprintf ("unsupported identifier '%s'", tok);
        return;
      endif
      out = [out " " mapped];
      continue;
    endif

    ## Two-character element-wise operators.
    if (i < n)
      two = src(i:i+1);
      switch (two)
        case {".^", ".*", "./", ".+", ".-"}
          op = map_op(two);
          out = [out " " op];
          i += 2;
          continue;
      endswitch
    endif

    ## Single-character operators and parentheses.
    switch (ch)
      case {"+", "-", "*", "/", "^", "(", ")", ","}
        if (ch == "^")
          op = "**";
        else
          op = ch;
        endif
        out = [out " " op];
        i++;
      otherwise
        why = sprintf ("unsupported character '%s'", ch);
        return;
    endswitch
  endwhile

  fexpr = strtrim (out);
  ok = true;

endfunction


## Read a numeric literal starting at position p.
function [tok, p] = read_number (s, p)
  tok = "";
  n = numel (s);
  while (p <= n && isstrprop (s(p), "digit"))
    tok = [tok s(p)];
    p++;
  endwhile
  if (p <= n && s(p) == ".")
    tok = [tok s(p)];
    p++;
    while (p <= n && isstrprop (s(p), "digit"))
      tok = [tok s(p)];
      p++;
    endwhile
  endif
  if (p <= n && (s(p) == "e" || s(p) == "E"))
    save = p;
    tok = [tok s(p)];
    p++;
    if (p <= n && (s(p) == "+" || s(p) == "-"))
      tok = [tok s(p)];
      p++;
    endif
    if (p > n || ! isstrprop (s(p), "digit"))
      tok = save;              ## not a valid exponent; stop here
      p = save;
    else
      while (p <= n && isstrprop (s(p), "digit"))
        tok = [tok s(p)];
        p++;
      endwhile
    endif
  endif
  ## Octave complex literal marker.
  if (p <= n && (s(p) == "i" || s(p) == "j"))
    tok = "";
    p++;
  endif
endfunction


## Read an identifier starting at position p.
function [tok, p] = read_ident (s, p)
  tok = "";
  n = numel (s);
  while (p <= n && (isstrprop (s(p), "alphanum") || s(p) == "_"))
    tok = [tok s(p)];
    p++;
  endwhile
endfunction


function [mapped, ok] = map_ident (id)
  mapped = "";
  ok = true;
  switch (lower (id))
    case "x"
      mapped = "t";
    case "pi"
      mapped = "3.14159265358979323846d0";
    case "inf"
      mapped = "huge(0.0_c_double)";
    case "eps"
      mapped = "epsilon(0.0_c_double)";
    case {"sin", "cos", "tan", "asin", "acos", "atan", "atan2", ...
          "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", ...
          "exp", "log", "log10", "sqrt", "abs", "sign", ...
          "floor", "ceil", "mod", "hypot", "min", "max", ...
          "erf", "erfc", "gamma"}
      mapped = lower (id);
    case "fix"
      mapped = "aint";
    case "round"
      mapped = "anint";
    case "rem"
      mapped = "mod";
    case "lgamma"
      mapped = "log_gamma";
    otherwise
      ok = false;
  endswitch
endfunction


function op = map_op (two)
  switch (two)
    case ".^"
      op = "**";
    case ".*"
      op = "*";
    case "./"
      op = "/";
    case ".+"
      op = "+";
    case ".-"
      op = "-";
  endswitch
endfunction
