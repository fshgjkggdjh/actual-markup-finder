function main()
% ACTUALMARKUPFINDER Menu-driven installment-rate calculator.

    tolerance = 1e-8;
    maxIterations = 1000;

    while true
        fprintf('\n=== Actual Markup Finder ===\n');
        fprintf('1. Analyze one installment plan\n');
        fprintf('2. Compare two installment plans\n');
        fprintf('3. Demonstrate method failures\n');
        fprintf('4. Exit\n');
        choice = read_integer('Select an option: ', 1, 4);

        if choice == 4
            fprintf('Goodbye.\n');
            return;
        elseif choice == 3
            run_failure_demo(tolerance, maxIterations);
        elseif choice == 1
            plan = read_plan('Plan');
            analyze_plan(plan, tolerance, maxIterations);
        else
            plan1 = read_plan('Plan 1');
            plan2 = read_plan('Plan 2');
            compare_plans(plan1, plan2, tolerance, maxIterations);
        end
    end
end

function plan = read_plan(label)
    fprintf('\nEnter details for %s:\n', label);
    plan.cashPrice = read_positive([label ' cash price (Rs): ']);
    plan.downPayment = read_nonnegative([label ' down payment (Rs): ']);
    while plan.downPayment >= plan.cashPrice
        fprintf('Down payment must be less than the cash price.\n');
        plan.downPayment = read_nonnegative([label ' down payment (Rs): ']);
    end
    plan.payment = read_positive([label ' monthly installment (Rs): ']);
    plan.months = read_integer([label ' number of months: '], 1, 100000);
    plan.principal = plan.cashPrice - plan.downPayment;
end

function analyze_plan(plan, tolerance, maxIterations)
    if plan.payment * plan.months < plan.principal
        fprintf(['No nonnegative monthly rate fits these inputs: total installments ' ...
                 'are less than the financed amount.\n']);
        return;
    end

    methods = run_methods(plan, tolerance, maxIterations);
    print_plan_summary(plan, methods(1).root);
    for k = 1:numel(methods)
        print_method(methods(k), plan.principal);
    end
    print_error_comparison(methods);
    plot_method_results(plan, methods);
end

function compare_plans(plan1, plan2, tolerance, maxIterations)
    if plan1.payment * plan1.months < plan1.principal || ...
            plan2.payment * plan2.months < plan2.principal
        fprintf(['Each plan must have total installments at least equal to its ' ...
                 'financed amount to admit a nonnegative rate.\n']);
        return;
    end
    plans = [plan1, plan2];
    methods1 = run_methods(plan1, tolerance, maxIterations);
    methods2 = run_methods(plan2, tolerance, maxIterations);
    roots = [methods1(1).root, methods2(1).root];

    costs = [plan1.downPayment + plan1.payment * plan1.months, ...
        plan2.downPayment + plan2.payment * plan2.months];
    fprintf('\nPlan comparison:\n');
    fprintf('%-12s %14s %14s %14s %18s\n', 'Plan', 'Monthly rate', ...
        'Nominal/year', 'Effective/year', 'Total paid (Rs)');
    for k = 1:2
        rate = roots(k);
        fprintf('%-12d %13.4f%% %13.4f%% %13.4f%% %18.2f\n', k, ...
            100 * rate, 100 * 12 * rate, 100 * ((1 + rate)^12 - 1), costs(k));
    end
    if costs(1) < costs(2)
        fprintf('Plan 1 has the lower total amount paid.\n');
    elseif costs(2) < costs(1)
        fprintf('Plan 2 has the lower total amount paid.\n');
    else
        fprintf('Both plans have the same total amount paid.\n');
    end
    if roots(1) ~= roots(2)
        fprintf('Lower effective annual rate: Plan %d.\n', 1 + (roots(2) < roots(1)));
    end
    plot_plan_comparison(plans, roots);
end

function methods = run_methods(plan, tolerance, maxIterations)
    p = plan.principal;
    a = plan.payment;
    n = plan.months;
    [bracketLow, bracketHigh, valid] = get_rate_bracket(p, a, n);
    if ~valid
        error('ActualMarkupFinder:NoPositiveRate', ...
            'A positive rate cannot be bracketed for these inputs.');
    end

    [rootB, infoB] = bisection_method(p, a, n, tolerance, maxIterations);
    [rootF, infoF] = fixed_point_method(p, a, n, 0.05, tolerance, maxIterations);
    [rootN, infoN] = newton_method(p, a, n, 0.05, tolerance, maxIterations);
    [rootS, infoS] = secant_method(p, a, n, bracketLow, bracketHigh, ...
        tolerance, maxIterations);
    methods = struct('name', {'Bisection', 'Fixed-point', ...
        'Newton-Raphson', 'Secant'}, 'root', {rootB, rootF, rootN, rootS}, ...
        'info', {infoB, infoF, infoN, infoS});
end

function [low, high, valid] = get_rate_bracket(p, a, n)
    low = 0;
    high = 0.1;
    valid = (a * n >= p);
    if ~valid
        return;
    end
    fLow = loan_model(low, p, a, n);
    fHigh = loan_model(high, p, a, n);
    while fLow * fHigh > 0 && high < 1e6
        high = high * 2;
        fHigh = loan_model(high, p, a, n);
    end
    valid = fLow * fHigh <= 0;
end

function print_plan_summary(plan, monthlyRate)
    apparentMarkup = (plan.payment * plan.months - plan.principal) / plan.principal;
    fprintf('\nFinanced amount: Rs %.2f\n', plan.principal);
    fprintf('Total installments: Rs %.2f\n', plan.payment * plan.months);
    fprintf('Simple total markup: %.4f%%\n', 100 * apparentMarkup);
    fprintf('Actual monthly rate: %.6f%%\n', 100 * monthlyRate);
    fprintf('Actual nominal yearly rate: %.4f%%\n', 1200 * monthlyRate);
    fprintf('Actual effective yearly rate: %.4f%%\n', ...
        100 * ((1 + monthlyRate)^12 - 1));
end

function print_method(method, principal)
    info = method.info;
    fprintf('\n%s: %s (%d iterations)\n', method.name, ...
        status_text(info), info.iterations);
    fprintf('%5s %16s %16s %14s %14s %14s\n', 'Iter', 'Rate', 'f(rate)', ...
        'Abs step', 'Rel step', 'Pct step');
    for row = 1:size(info.history, 1)
        values = info.history(row, :);
        fprintf('%5d %16.9g %16.8g %14.5g %14.5g %14.5g\n', ...
            values(1), values(2), values(3), values(4), values(5), 100 * values(5));
    end
    residual = abs(loan_model(method.root, principal, ...
        info.payment, info.months));
    fprintf('Final monthly rate: %.8f%%; final absolute payment residual: Rs %.6g\n', ...
        100 * method.root, residual);
end

function print_error_comparison(methods)
    reference = methods(1).root;
    fprintf('\nMethod error comparison (Bisection result is the reference):\n');
    fprintf('%-18s %16s %16s %16s\n', 'Method', 'Abs rate error', ...
        'Relative error', 'Percentage error');
    for k = 1:numel(methods)
        if methods(k).info.converged && isfinite(methods(k).root)
            absoluteError = abs(methods(k).root - reference);
            relativeError = absoluteError / max(abs(reference), eps);
            fprintf('%-18s %16.8g %15.8g%% %15.8g%%\n', methods(k).name, ...
                absoluteError, 100 * relativeError, 100 * relativeError);
        else
            fprintf('%-18s %16s %16s %16s\n', methods(k).name, ...
                'not converged', 'not converged', 'not converged');
        end
    end
end

function text = status_text(info)
    if info.converged
        text = 'converged';
    else
        text = ['did not converge - ' info.message];
    end
end

function run_failure_demo(tolerance, maxIterations)
    fprintf('\nFailure demonstrations (using the example plan):\n');
    p = 150000;
    a = 14500;
    n = 12;

    [badNewtonRoot, badNewton] = newton_method(p, a, n, 10, ...
        tolerance, maxIterations);
    fprintf('\nNewton-Raphson with poor initial guess r0 = 10:\n');
    fprintf('Result: %.8g; %s; %d iterations.\n', badNewtonRoot, ...
        status_text(badNewton), badNewton.iterations);

    [badFixedRoot, badFixed] = fixed_point_method(p, a, n, 0.05, ...
        tolerance, maxIterations, 'unsuitable');
    fprintf('\nFixed-point with an unsuitable, over-relaxed g(r):\n');
    fprintf('Result: %.8g; %s; %d iterations.\n', badFixedRoot, ...
        status_text(badFixed), badFixed.iterations);
end

function value = read_positive(prompt)
    while true
        value = input(prompt);
        if isnumeric(value) && isscalar(value) && isfinite(value) && value > 0
            return;
        end
        fprintf('Enter a finite number greater than zero.\n');
    end
end

function value = read_nonnegative(prompt)
    while true
        value = input(prompt);
        if isnumeric(value) && isscalar(value) && isfinite(value) && value >= 0
            return;
        end
        fprintf('Enter a finite number greater than or equal to zero.\n');
    end
end

function value = read_integer(prompt, minimum, maximum)
    while true
        value = input(prompt);
        if isnumeric(value) && isscalar(value) && isfinite(value) && ...
                value == fix(value) && value >= minimum && value <= maximum
            return;
        end
        fprintf('Enter an integer from %d through %d.\n', minimum, maximum);
    end
end
