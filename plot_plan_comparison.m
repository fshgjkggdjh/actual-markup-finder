function plot_plan_comparison(plans, rates)
% PLOT_PLAN_COMPARISON Compare monthly and effective annual rates for two plans.

    effectiveRates = (1 + rates).^12 - 1;
    figure('Name', 'Installment plan comparison');
    bar(100 * [rates(:), effectiveRates(:)]);
    set(gca, 'XTickLabel', {'Plan 1', 'Plan 2'});
    ylabel('Rate (%)');
    title('Installment plan rate comparison');
    legend('Monthly rate', 'Effective annual rate', 'Location', 'best');
    grid on;

    fprintf('Plan 1: financed Rs %.2f, monthly installment Rs %.2f, %d months.\n', ...
        plans(1).principal, plans(1).payment, plans(1).months);
    fprintf('Plan 2: financed Rs %.2f, monthly installment Rs %.2f, %d months.\n', ...
        plans(2).principal, plans(2).payment, plans(2).months);
end
