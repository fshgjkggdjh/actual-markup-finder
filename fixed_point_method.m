function [root, info] = fixed_point_method(principal, payment, months, initialGuess, tolerance, maxIterations, mode)
% FIXED_POINT_METHOD Solve using r = payment/principal*(1-(1+r)^(-months)).
% Optional mode "unsuitable" intentionally uses an over-relaxed map for the demo.

    if nargin < 7
        mode = 'standard';
    end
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
        residual = loan_model(root, principal, payment, months);
        if strcmp(mode, 'unsuitable')
            next = root + 10 * residual / principal;
        else
            next = (payment / principal) * (1 - (1 + root)^(-months));
        end

        if ~isfinite(next) || next < 0
            info.message = 'iteration left the valid nonnegative-rate domain';
            info.iterations = iteration - 1;
            return;
        end
        [absoluteStep, relativeStep] = step_errors(next, previous);
        info.history(end + 1, :) = [iteration, next, ...
            loan_model(next, principal, payment, months), ...
            absoluteStep, relativeStep]; %#ok<AGROW>
        root = next;
        info.iterations = iteration;
        if abs(loan_model(root, principal, payment, months)) <= ...
                tolerance * max(principal, 1)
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
