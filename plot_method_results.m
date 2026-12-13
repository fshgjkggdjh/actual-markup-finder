function plot_method_results(plan, methods)
% PLOT_METHOD_RESULTS Plot the residual and method convergence histories.

    [~, upper] = get_plot_range(plan.principal, plan.payment, plan.months);
    rates = linspace(0, upper, 500);
    residuals = zeros(size(rates));
    for k = 1:numel(rates)
        residuals(k) = loan_model(rates(k), plan.principal, ...
            plan.payment, plan.months);
    end

    figure('Name', 'Installment rate analysis');
    subplot(1, 2, 1);
    plot(100 * rates, residuals, 'LineWidth', 1.5);
    hold on;
    plot([0, 100 * upper], [0, 0], '--k');
    hold off;
    xlabel('Monthly rate (%)');
    ylabel('Present-value residual (Rs)');
    title('f(r) and its root');
    grid on;

    subplot(1, 2, 2);
    hold on;
    for k = 1:numel(methods)
        history = methods(k).info.history;
        if ~isempty(history)
            plot(history(:, 1), 100 * history(:, 2), '-o', ...
                'DisplayName', methods(k).name);
        end
    end
    hold off;
    xlabel('Iteration');
    ylabel('Estimated monthly rate (%)');
    title('Convergence by method');
    legend('Location', 'best');
    grid on;
end

function [lower, upper] = get_plot_range(principal, payment, months)
    lower = 0;
    upper = 0.1;
    while loan_model(upper, principal, payment, months) > 0 && upper < 1e6
        upper = upper * 2;
    end
    upper = max(upper, 0.05);
end
