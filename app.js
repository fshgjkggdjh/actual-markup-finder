(() => {
  "use strict";

  const METHODS = ["Bisection", "Fixed-point", "Newton-Raphson", "Secant"];
  const COLORS = ["#4667e8", "#13a179", "#ef9b34", "#a05bd5"];
  const TOLERANCE = 1e-10;
  const MAX_ITERATIONS = 1000;
  let latestMethods = [];
  let latestPlan = null;

  const byId = (id) => document.getElementById(id);
  const currency = new Intl.NumberFormat("en-PK", {
    style: "currency", currency: "PKR", maximumFractionDigits: 0
  });
  const percent = (rate, digits = 4) => `${(rate * 100).toFixed(digits)}%`;

  function model(rate, plan) {
    if (!Number.isFinite(rate) || rate <= -1) return { value: NaN, derivative: NaN };
    const { principal, payment, months } = plan;
    if (Math.abs(rate) < 1e-7) {
      let value = -principal;
      let derivative = 0;
      for (let month = 1; month <= months; month += 1) {
        value += payment;
        derivative -= month * payment;
      }
      return { value, derivative };
    }
    const discount = (1 + rate) ** (-months);
    const factor = (1 - discount) / rate;
    const derivativeFactor = (months * (1 + rate) ** (-months - 1) * rate -
      (1 - discount)) / (rate * rate);
    return {
      value: payment * factor - principal,
      derivative: payment * derivativeFactor
    };
  }

  function buildPlan(cashPrice, downPayment, payment, months) {
    const values = [cashPrice, downPayment, payment, months];
    if (values.some((value) => !Number.isFinite(value)) ||
        cashPrice <= 0 || downPayment < 0 || downPayment >= cashPrice ||
        payment <= 0 || !Number.isInteger(months) || months < 1) {
      throw new Error("Enter valid positive amounts and a whole number of months. Down payment must be less than the cash price.");
    }
    const plan = { cashPrice, downPayment, payment, months, principal: cashPrice - downPayment };
    if (payment * months < plan.principal) {
      throw new Error("Total installments are below the financed amount, so no nonnegative monthly rate fits this plan.");
    }
    return plan;
  }

  function getBracket(plan) {
    let high = 0.1;
    while (model(high, plan).value > 0 && high < 1e6) high *= 2;
    if (model(high, plan).value > 0) throw new Error("Could not find a positive-rate search interval.");
    return [0, high];
  }

  function makeResult(root, history, converged, message) {
    return { root, history, converged, message, iterations: history.length };
  }

  function solveBisection(plan) {
    if (plan.payment * plan.months === plan.principal) return makeResult(0, [], true, "Zero-rate solution");
    let [low, high] = getBracket(plan);
    let fLow = model(low, plan).value;
    let root = NaN;
    let previous = NaN;
    const history = [];
    for (let i = 1; i <= MAX_ITERATIONS; i += 1) {
      root = (low + high) / 2;
      const fRoot = model(root, plan).value;
      history.push({ iteration: i, root, residual: fRoot, step: stepSize(root, previous) });
      if (Math.abs(fRoot) <= TOLERANCE * plan.principal ||
          (high - low) / 2 <= TOLERANCE * Math.max(Math.abs(root), 1e-12)) {
        return makeResult(root, history, true, "Tolerance reached");
      }
      if (fLow * fRoot > 0) {
        low = root;
        fLow = fRoot;
      } else {
        high = root;
      }
      previous = root;
    }
    return makeResult(root, history, false, "Maximum iterations reached");
  }

  function stepSize(current, previous) {
    return Number.isFinite(previous) ? Math.abs(current - previous) : NaN;
  }

  function solveFixedPoint(plan, initial = 0.05, unsuitable = false) {
    if (plan.payment * plan.months === plan.principal) return makeResult(0, [], true, "Zero-rate solution");
    let root = initial;
    const history = [];
    for (let i = 1; i <= MAX_ITERATIONS; i += 1) {
      const residual = model(root, plan).value;
      const next = unsuitable
        ? root + 10 * residual / plan.principal
        : (plan.payment / plan.principal) * (1 - (1 + root) ** (-plan.months));
      if (!Number.isFinite(next) || next < 0) {
        return makeResult(root, history, false, "Iteration left the valid nonnegative-rate domain");
      }
      const nextResidual = model(next, plan).value;
      history.push({ iteration: i, root: next, residual: nextResidual, step: stepSize(next, root) });
      root = next;
      if (Math.abs(nextResidual) <= TOLERANCE * plan.principal) {
        return makeResult(root, history, true, "Tolerance reached");
      }
    }
    return makeResult(root, history, false, "Maximum iterations reached");
  }

  function solveNewton(plan, initial = 0.05) {
    if (plan.payment * plan.months === plan.principal) return makeResult(0, [], true, "Zero-rate solution");
    let root = initial;
    const history = [];
    for (let i = 1; i <= MAX_ITERATIONS; i += 1) {
      const { value, derivative } = model(root, plan);
      if (!Number.isFinite(value) || !Number.isFinite(derivative) || Math.abs(derivative) < Number.EPSILON) {
        return makeResult(root, history, false, "Invalid or near-zero derivative");
      }
      const next = root - value / derivative;
      if (!Number.isFinite(next) || next < 0) {
        return makeResult(root, history, false, "Iteration left the valid nonnegative-rate domain");
      }
      const nextResidual = model(next, plan).value;
      history.push({ iteration: i, root: next, residual: nextResidual, step: stepSize(next, root) });
      root = next;
      if (Math.abs(nextResidual) <= TOLERANCE * plan.principal) {
        return makeResult(root, history, true, "Tolerance reached");
      }
    }
    return makeResult(root, history, false, "Maximum iterations reached");
  }

  function solveSecant(plan, x0, x1) {
    if (plan.payment * plan.months === plan.principal) return makeResult(0, [], true, "Zero-rate solution");
    let f0 = model(x0, plan).value;
    let f1 = model(x1, plan).value;
    const history = [];
    for (let i = 1; i <= MAX_ITERATIONS; i += 1) {
      const denominator = f1 - f0;
      if (!Number.isFinite(denominator) || Math.abs(denominator) < Number.EPSILON) {
        return makeResult(x1, history, false, "Secant denominator is zero or invalid");
      }
      const next = x1 - f1 * (x1 - x0) / denominator;
      if (!Number.isFinite(next) || next < 0) {
        return makeResult(x1, history, false, "Iteration left the valid nonnegative-rate domain");
      }
      const f2 = model(next, plan).value;
      history.push({ iteration: i, root: next, residual: f2, step: stepSize(next, x1) });
      if (Math.abs(f2) <= TOLERANCE * plan.principal) {
        return makeResult(next, history, true, "Tolerance reached");
      }
      x0 = x1;
      f0 = f1;
      x1 = next;
      f1 = f2;
    }
    return makeResult(x1, history, false, "Maximum iterations reached");
  }

  function solveAll(plan) {
    const [low, high] = getBracket(plan);
    return [
      solveBisection(plan),
      solveFixedPoint(plan),
      solveNewton(plan),
      solveSecant(plan, low, high)
    ];
  }

  function readMainPlan() {
    return buildPlan(
      Number(byId("cash-price").value),
      Number(byId("down-payment").value),
      Number(byId("payment").value),
      Number(byId("months").value)
    );
  }

  function renderPlan(plan, methods) {
    latestPlan = plan;
    latestMethods = methods;
    const base = methods[0].root;
    byId("monthly-rate").textContent = percent(base, 6);
    byId("nominal-rate").textContent = percent(12 * base);
    byId("effective-rate").textContent = percent((1 + base) ** 12 - 1);
    byId("principal-value").textContent = currency.format(plan.principal);
    byId("total-paid").textContent = currency.format(plan.downPayment + plan.payment * plan.months);
    byId("simple-markup").textContent = percent((plan.payment * plan.months - plan.principal) / plan.principal);
    byId("result-status").textContent = "Calculated";
    byId("result-status").classList.add("success");
    byId("result-message").textContent = "The annual effective rate accounts for monthly compounding. Compare it with the advertised markup before choosing a plan.";
    byId("result-message").classList.remove("error");
    renderMethods(methods);
    drawFunctionChart(plan, base);
    drawConvergenceChart(methods, base);
  }

  function renderMethods(methods) {
    const reference = methods[0].root;
    byId("method-summary").innerHTML = methods.map((result, index) => {
      const absolute = result.converged ? Math.abs(result.root - reference) : NaN;
      const relative = result.converged ? absolute / Math.max(Math.abs(reference), Number.EPSILON) : NaN;
      return `<tr>
        <td>${METHODS[index]}</td>
        <td class="method-status ${result.converged ? "" : "failed"}">${result.converged ? "Converged" : "Did not converge"}</td>
        <td>${result.iterations}</td>
        <td>${Number.isFinite(result.root) ? percent(result.root, 6) : "—"}</td>
        <td>${Number.isFinite(absolute) ? absolute.toExponential(3) : "—"}</td>
        <td>${Number.isFinite(relative) ? percent(relative, 5) : "—"}</td>
      </tr>`;
    }).join("");
    byId("iteration-tables").innerHTML = methods.map((result, index) => {
      const rows = result.history.map((item) => `<tr>
        <td>${item.iteration}</td><td>${percent(item.root, 8)}</td>
        <td>${item.residual.toFixed(6)}</td>
        <td>${Number.isFinite(item.step) ? item.step.toExponential(3) : "—"}</td>
        <td>${Number.isFinite(item.step) ? percent(item.step / Math.max(Math.abs(item.root), Number.EPSILON), 5) : "—"}</td>
      </tr>`).join("");
      return `<div class="iteration-block"><h3>${METHODS[index]} · ${result.message}</h3>
        <div class="table-wrap"><table><thead><tr><th>Iteration</th><th>Rate</th><th>f(rate)</th><th>Absolute step</th><th>Relative step</th></tr></thead>
        <tbody>${rows || `<tr><td colspan="5">No iteration steps.</td></tr>`}</tbody></table></div></div>`;
    }).join("");
  }

  function canvasContext(canvas) {
    const rect = canvas.getBoundingClientRect();
    const ratio = window.devicePixelRatio || 1;
    canvas.width = Math.max(1, Math.floor(rect.width * ratio));
    canvas.height = Math.floor(230 * ratio);
    const context = canvas.getContext("2d");
    context.setTransform(ratio, 0, 0, ratio, 0, 0);
    return { context, width: rect.width, height: 230 };
  }

  function drawAxes(context, width, height, labels) {
    const left = 51, right = 12, top = 14, bottom = 34;
    context.clearRect(0, 0, width, height);
    context.font = "10px Segoe UI, sans-serif";
    context.strokeStyle = "#e7ebf2";
    context.fillStyle = "#7a8497";
    context.lineWidth = 1;
    for (let i = 0; i <= 4; i += 1) {
      const y = top + (height - top - bottom) * i / 4;
      context.beginPath(); context.moveTo(left, y); context.lineTo(width - right, y); context.stroke();
      context.fillText(labels.y(i), 2, y + 3);
    }
    context.beginPath();
    context.moveTo(left, top); context.lineTo(left, height - bottom); context.lineTo(width - right, height - bottom);
    context.strokeStyle = "#b9c1cf"; context.stroke();
    return { left, right, top, bottom, plotWidth: width - left - right, plotHeight: height - top - bottom };
  }

  function drawFunctionChart(plan, root) {
    const canvas = byId("function-chart");
    const { context: ctx, width, height } = canvasContext(canvas);
    const bracket = getBracket(plan);
    const maxRate = Math.max(bracket[1], root * 1.4, 0.05);
    const samples = 100;
    const values = Array.from({ length: samples + 1 }, (_, i) =>
      model(maxRate * i / samples, plan).value / plan.principal);
    const minY = Math.min(...values, 0), maxY = Math.max(...values, 0);
    const range = Math.max(maxY - minY, 1e-9);
    const axes = drawAxes(ctx, width, height, { y: (i) => (maxY - range * i / 4).toFixed(2) });
    const yAtZero = axes.top + (maxY / range) * axes.plotHeight;
    ctx.strokeStyle = "#9ca7b8"; ctx.setLineDash([4, 4]);
    ctx.beginPath(); ctx.moveTo(axes.left, yAtZero); ctx.lineTo(width - axes.right, yAtZero); ctx.stroke(); ctx.setLineDash([]);
    ctx.strokeStyle = COLORS[0]; ctx.lineWidth = 2;
    ctx.beginPath();
    values.forEach((value, i) => {
      const x = axes.left + i / samples * axes.plotWidth;
      const y = axes.top + (maxY - value) / range * axes.plotHeight;
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    });
    ctx.stroke();
    const rootX = axes.left + root / maxRate * axes.plotWidth;
    ctx.fillStyle = COLORS[0]; ctx.beginPath(); ctx.arc(rootX, yAtZero, 4, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = "#7a8497"; ctx.font = "10px Segoe UI, sans-serif";
    ctx.fillText("0%", axes.left - 4, height - 12);
    ctx.fillText(`${(maxRate * 100).toFixed(1)}% monthly`, width - 95, height - 12);
  }

  function drawConvergenceChart(methods, root) {
    const canvas = byId("convergence-chart");
    const { context: ctx, width, height } = canvasContext(canvas);
    const maxIterations = Math.max(...methods.map((method) => method.history.length), 2);
    const allRates = methods.flatMap((method) => method.history.map((entry) => entry.root));
    const low = Math.min(0, ...allRates, root);
    const high = Math.max(root * 1.15, ...allRates, 0.01);
    const span = Math.max(high - low, 0.01);
    const axes = drawAxes(ctx, width, height, { y: (i) => `${((high - span * i / 4) * 100).toFixed(1)}%` });
    methods.forEach((method, index) => {
      if (!method.history.length) return;
      ctx.strokeStyle = COLORS[index]; ctx.fillStyle = COLORS[index]; ctx.lineWidth = 1.8;
      ctx.beginPath();
      method.history.forEach((entry, point) => {
        const x = axes.left + (entry.iteration - 1) / Math.max(maxIterations - 1, 1) * axes.plotWidth;
        const y = axes.top + (high - entry.root) / span * axes.plotHeight;
        if (point === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      });
      ctx.stroke();
    });
    const legendY = height - 10;
    let legendX = axes.left;
    ctx.font = "9px Segoe UI, sans-serif";
    METHODS.forEach((name, index) => {
      ctx.fillStyle = COLORS[index]; ctx.fillRect(legendX, legendY - 7, 9, 3);
      ctx.fillStyle = "#667187"; ctx.fillText(name, legendX + 13, legendY);
      legendX += ctx.measureText(name).width + 26;
    });
  }

  function showFormError(error) {
    const element = byId("form-error");
    element.textContent = error.message;
    element.hidden = false;
    byId("result-status").textContent = "Check inputs";
    byId("result-status").classList.remove("success");
    byId("result-message").textContent = error.message;
    byId("result-message").classList.add("error");
  }

  byId("plan-form").addEventListener("submit", (event) => {
    event.preventDefault();
    byId("form-error").hidden = true;
    try {
      const plan = readMainPlan();
      renderPlan(plan, solveAll(plan));
    } catch (error) {
      showFormError(error);
    }
  });

  byId("example-button").addEventListener("click", () => {
    byId("cash-price").value = "150000";
    byId("down-payment").value = "0";
    byId("payment").value = "14500";
    byId("months").value = "12";
    byId("plan-form").requestSubmit();
  });

  byId("compare-button").addEventListener("click", () => {
    const errorElement = byId("compare-error");
    errorElement.hidden = true;
    try {
      const planA = buildPlan(Number(byId("a-price").value), Number(byId("a-down").value),
        Number(byId("a-payment").value), Number(byId("a-months").value));
      const planB = buildPlan(Number(byId("b-price").value), Number(byId("b-down").value),
        Number(byId("b-payment").value), Number(byId("b-months").value));
      const rates = [solveBisection(planA).root, solveBisection(planB).root];
      const plans = [planA, planB];
      const totals = plans.map((plan) => plan.downPayment + plan.payment * plan.months);
      byId("comparison-table").innerHTML = plans.map((plan, i) => `
        <tr><td>Plan ${i === 0 ? "A" : "B"}</td><td>${percent(rates[i], 6)}</td>
        <td>${percent((1 + rates[i]) ** 12 - 1)}</td><td>${currency.format(totals[i])}</td></tr>`).join("");
      const cheaper = totals[0] === totals[1] ? "Both plans have the same total paid."
        : `Plan ${totals[0] < totals[1] ? "A" : "B"} has the lower total amount paid.`;
      const lowerRate = rates[0] === rates[1] ? "Both have the same effective annual rate."
        : `Plan ${rates[0] < rates[1] ? "A" : "B"} has the lower effective annual rate.`;
      byId("comparison-verdict").textContent = `${cheaper} ${lowerRate}`;
      byId("comparison-output").hidden = false;
      drawComparisonChart(rates);
    } catch (error) {
      errorElement.textContent = error.message;
      errorElement.hidden = false;
      byId("comparison-output").hidden = true;
    }
  });

  function drawComparisonChart(rates) {
    const canvas = byId("comparison-chart");
    const { context: ctx, width, height } = canvasContext(canvas);
    const max = Math.max(...rates.map((rate) => (1 + rate) ** 12 - 1), 0.01) * 1.2;
    const axes = drawAxes(ctx, width, height, { y: (i) => `${(max * (1 - i / 4) * 100).toFixed(0)}%` });
    rates.forEach((rate, index) => {
      const monthly = rate;
      const annual = (1 + rate) ** 12 - 1;
      const center = axes.left + axes.plotWidth * (index + 0.5) / 2;
      const barWidth = Math.min(32, axes.plotWidth / 8);
      [[monthly, COLORS[0], -barWidth / 2], [annual, COLORS[1], barWidth / 2]].forEach(([value, color, offset]) => {
        const barHeight = value / max * axes.plotHeight;
        ctx.fillStyle = color;
        ctx.fillRect(center + offset - barWidth / 2, height - axes.bottom - barHeight, barWidth - 3, barHeight);
      });
      ctx.fillStyle = "#667187"; ctx.font = "10px Segoe UI, sans-serif";
      ctx.fillText(`Plan ${index === 0 ? "A" : "B"}`, center - 18, height - 12);
    });
    ctx.fillStyle = COLORS[0]; ctx.fillRect(axes.left + 5, 6, 9, 5);
    ctx.fillStyle = "#667187"; ctx.fillText("Monthly rate", axes.left + 19, 12);
    ctx.fillStyle = COLORS[1]; ctx.fillRect(axes.left + 100, 6, 9, 5);
    ctx.fillStyle = "#667187"; ctx.fillText("Effective yearly", axes.left + 114, 12);
  }

  byId("failure-button").addEventListener("click", () => {
    const example = buildPlan(150000, 0, 14500, 12);
    const newton = solveNewton(example, 10);
    const fixed = solveFixedPoint(example, 0.05, true);
    const output = byId("demo-results");
    output.innerHTML = `<div>Newton-Raphson, initial rate 10 (1000%):<strong>${newton.converged ? `Converged in ${newton.iterations} iterations` : `${newton.message} (after ${newton.iterations} iterations)`}</strong></div>
      <div>Over-relaxed fixed-point iteration:<strong>${fixed.converged ? `Converged in ${fixed.iterations} iterations` : `${fixed.message} (after ${fixed.iterations} iterations)`}</strong></div>`;
    output.hidden = false;
  });

  window.addEventListener("resize", () => {
    if (latestPlan) {
      drawFunctionChart(latestPlan, latestMethods[0].root);
      drawConvergenceChart(latestMethods, latestMethods[0].root);
    }
    if (!byId("comparison-output").hidden) byId("compare-button").click();
  });

  byId("example-button").click();
})();
