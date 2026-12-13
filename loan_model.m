function [f, df] = loan_model(r, principal, payment, months)
% LOAN_MODEL Annuity present-value residual and its derivative.
% f(r) = payment * (1 - (1+r)^(-months)) / r - principal.

    if ~isscalar(r) || ~isfinite(r) || r <= -1
        f = NaN;
        df = NaN;
        return;
    end

    if abs(r) < 1e-6
        n = months;
        factor = n - n * (n + 1) * r / 2 ...
            + n * (n + 1) * (n + 2) * r^2 / 6 ...
            - n * (n + 1) * (n + 2) * (n + 3) * r^3 / 24;
        factorDerivative = -n * (n + 1) / 2 ...
            + n * (n + 1) * (n + 2) * r / 3 ...
            - n * (n + 1) * (n + 2) * (n + 3) * r^2 / 8;
        f = payment * factor - principal;
        df = payment * factorDerivative;
        return;
    end

    discount = (1 + r)^(-months);
    factor = (1 - discount) / r;
    factorDerivative = (months * (1 + r)^(-months - 1) * r ...
        - (1 - discount)) / r^2;
    f = payment * factor - principal;
    df = payment * factorDerivative;
end
