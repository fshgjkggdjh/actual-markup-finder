function [root, info] = bisection_method(principal, payment, months, tolerance, maxIterations)
% BISECTION_METHOD Solve the installment-rate equation with bisection.

    low = 0;
    high = 0.1;
    fLow = loan_model(low, principal, payment, months);
    fHigh = loan_model(high, principal, payment, months);
    while fLow * fHigh > 0 && high < 1e6
        high = high * 2;
        fHigh = loan_model(high, principal, payment, months);
    end

    info = init_info(payment, months);
    root = NaN;
    if payment * months == principal
        root = 0;
        info.converged = true;
        info.message = 'zero-rate solution';
        return;
    elseif fLow * fHigh > 0
        info.message = 'could not find a sign-changing bracket';
        return;
    end

    previous = NaN;
    for iteration = 1:maxIterations
        root = (low + high) / 2;
        fRoot = loan_model(root, principal, payment, months);
        [absoluteStep, relativeStep] = step_errors(root, previous);
        info.history(end + 1, :) = [iteration, root, fRoot, ...
            absoluteStep, relativeStep]; %#ok<AGROW>
        info.iterations = iteration;
        if abs(fRoot) <= tolerance * max(principal, 1) || ...
                (high - low) / 2 <= tolerance * max(abs(root), 1e-12)
            info.converged = true;
            info.message = 'tolerance reached';
            break;
        end
        if fLow * fRoot > 0
            low = root;
            fLow = fRoot;
        else
            high = root;
            fHigh = fRoot; %#ok<NASGU>
        end
        previous = root;
    end
    if ~info.converged
        info.message = 'maximum iterations reached';
    end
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
