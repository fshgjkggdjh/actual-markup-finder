function [root, info] = newton_method(principal, payment, months, initialGuess, tolerance, maxIterations)
% NEWTON_METHOD Solve the installment-rate equation with Newton-Raphson.

    root = initialGuess;
    info = init_info(payment, months);
    previous = NaN;
    if payment * months == principal
        root = 0;
        info.converged = true;
        info.message = 'zero-rate solution';
        return;
    end

    for iteration = 1:maxIterations
        [residual, derivative] = loan_model(root, principal, payment, months);
        if ~isfinite(residual) || ~isfinite(derivative) || abs(derivative) < eps
            info.message = 'invalid or near-zero derivative';
            return;
        end
        next = root - residual / derivative;
        if ~isfinite(next) || next < 0
            info.message = 'iteration left the valid nonnegative-rate domain';
            return;
        end
        [absoluteStep, relativeStep] = step_errors(next, previous);
        nextResidual = loan_model(next, principal, payment, months);
        info.history(end + 1, :) = [iteration, next, nextResidual, ...
            absoluteStep, relativeStep]; %#ok<AGROW>
        root = next;
        info.iterations = iteration;
        if abs(nextResidual) <= tolerance * max(principal, 1)
            info.converged = true;
            info.message = 'tolerance reached';
            return;
        end
        previous = root;
    end
    info.message = 'maximum iterations reached';
end

function info = init_info(payment, months)
    info = struct('converged', false, 'iterations', 0, 'history', zeros(0, 5), ...
        'message', '', 'payment', payment, 'months', months);
end

function [absoluteStep, relativeStep] = step_errors(current, previous)
    if isnan(previous)
        absoluteStep = NaN;
        relativeStep = NaN;
    else
        absoluteStep = abs(current - previous);
        relativeStep = absoluteStep / max(abs(current), eps);
    end
end
