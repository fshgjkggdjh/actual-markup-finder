# Actual Markup Finder

An educational installment-rate calculator with two interfaces:

- **Website:** `index.html` is a responsive, dependency-free browser app. Open
  it directly or serve this folder with any static web server.
- **MATLAB/Octave:** run `main` from this folder to use the menu-driven
  numerical-methods program.

The website solves for the monthly rate using Bisection, Fixed-point,
Newton-Raphson, and Secant methods. It includes a comparison of annual rates
and total payments, iteration tables, charts, and demonstrations of
non-convergence.

## GitHub Pages

Pushing a change to `main` runs `.github/workflows/pages.yml` and deploys the
website to GitHub Pages. In repository settings, make sure **Pages → Build and
deployment → Source** is set to **GitHub Actions**.

## Formula

The financed principal is cash price less the down payment. For monthly
installment `A`, financed amount `P`, duration `n`, and monthly rate `r`, the
solver finds the root of:

`f(r) = A(1 - (1 + r)^(-n)) / r - P`

The nominal annual rate is `12r`; the effective annual rate is `(1 + r)^12 - 1`.
This model assumes equal payments at the end of each month and is for education,
not financial advice.
