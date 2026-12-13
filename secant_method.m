function [root, info] = secant_method(principal, payment, months, firstGuess, secondGuess, tolerance, maxIterations)
% SECANT_METHOD Solve the installment-rate equation without a derivative.

    x0 = firstGuess;
    x1 = secondGuess;
    f0 = loan_model(x0, principal, payment, months);
    f1 = loan_model(x1, principal, payment, months);
    info = init_info(payment, months);
    root = x1;
    if payment * months == principal
        root = 0;
        info.converged = true;
        info.message = 'zero-rate solution';
        return;
    end

    for iteration = 1:maxIterations
        denominator = f1 - f0;
        if ~isfinite(denominator) || abs(denominator) < eps
            info.message = 'secant denominator is zero or invalid';
            return;
        end
        x2 = x1 - f1 * (x1 - x0) / denominator;
        if ~isfinite(x2) || x2 < 0
            info.message = 'iteration left the valid nonnegative-rate domain';
            return;
        end
        f2 = loan_model(x2, principal, payment, months);
        [absoluteStep, relativeStep] = step_errors(x2, x1);
        info.history(end + 1, :) = [iteration, x2, f2, ...
            absoluteStep, relativeStep]; %#ok<AGROW>
        root = x2;
        info.iterations = iteration;
        if abs(f2) <= tolerance * max(principal, 1)
            info.converged = true;
            info.message = 'tolerance reached';
            return;
        end
        x0 = x1;
        f0 = f1;
        x1 = x2;
        f1 = f2;
    end
    info.message = 'maximum iterations reached';
end

function info = init_info(payment, months)
    info = struct('converged', false, 'iterations', 0, 'history', zeros(0, 5), ...
        'message', '', 'payment', payment, 'months', months);
end

function [absoluteStep, relativeStep] = step_errors(current, previous)
    absoluteStep = abs(current - previous);
    relativeStep = absoluteStep / max(abs(current), eps);
end
