(() => {
  const config = window.DEVIN_DBA_CONFIG || {};
  const queryMeta = {
    order_history: { label: "order history", color: "#4aa8ff" },
    order_items: { label: "order items", color: "#ff65a3" },
    email_lookup: { label: "email lookup", color: "#ffd166" },
    pending_orders: { label: "pending orders", color: "#5df2c6" },
  };
  const queryNames = Object.keys(queryMeta);
  const chartWindowMs = 120000;
  const averageWindowMs = 5000;
  const maxPollingMs = 5 * 60 * 1000;

  const state = {
    samples: [],
    markers: [],
    indexFirstSeen: {},
    baselineIndexes: null,
    startedAt: Date.now(),
    inflight: false,
    latest: null,
    stopped: false,
  };

  const el = {
    dashboard: document.getElementById("dashboard"),
    summaryView: document.getElementById("summaryView"),
    averageLatency: document.getElementById("averageLatency"),
    errorCount: document.getElementById("errorCount"),
    connectionState: document.getElementById("connectionState"),
    heroMeta: document.querySelector(".hero-meta"),
    canvas: document.getElementById("latencyChart"),
    indexList: document.getElementById("indexList"),
    statementList: document.getElementById("statementList"),
    orderRows: document.getElementById("orderRows"),
    orderTiming: document.getElementById("orderTiming"),
    orderCustomer: document.getElementById("orderCustomer"),
    orderSpinner: document.getElementById("orderSpinner"),
    resumeOverlay: document.getElementById("resumeOverlay"),
    resumeButton: document.getElementById("resumeButton"),
    summaryGenerated: document.getElementById("summaryGenerated"),
    summaryCards: document.getElementById("summaryCards"),
    summaryPgbench: document.getElementById("summaryPgbench"),
  };

  function configured() {
    return config.functionUrl &&
      !config.functionUrl.includes("YOUR_PROJECT_REF") &&
      config.anonKey &&
      !config.anonKey.includes("YOUR_SUPABASE_ANON_KEY");
  }

  function setConnection(text, isError = false) {
    el.connectionState.textContent = text;
    el.heroMeta.classList.toggle("error", isError);
  }

  function prune(now) {
    state.samples = state.samples.filter((sample) => now - sample.t <= chartWindowMs);
  }

  function shortIndexDefinition(indexdef) {
    const match = indexdef.match(/on\s+public\.(\w+)\s+(?:using\s+\w+\s+)?\(([^)]+)\)/i);
    if (!match) return indexdef.replace(/^CREATE\s+(?:UNIQUE\s+)?INDEX\s+\S+\s+ON\s+/i, "").slice(0, 90);
    const columns = match[2]
      .split(",")
      .map((part) => part.trim().replace(/\s+(asc|desc|nulls\s+(first|last))/gi, ""))
      .join(", ");
    return `${match[1]}(${columns})`;
  }

  function discoverIndexes(indexes, now) {
    indexes = indexes.filter(Boolean);
    const names = new Set(indexes.map((idx) => idx.indexname));
    if (!state.baselineIndexes) {
      state.baselineIndexes = names;
      return;
    }
    for (const idx of indexes) {
      if (!state.baselineIndexes.has(idx.indexname) && !state.indexFirstSeen[idx.indexname]) {
        state.indexFirstSeen[idx.indexname] = now;
        state.markers.push({
          t: now,
          name: idx.indexname,
          label: shortIndexDefinition(idx.indexdef),
        });
      }
    }
  }

  function averageAndErrors(now) {
    const recent = state.samples.filter((sample) => now - sample.t <= averageWindowMs);
    const latencies = [];
    let errors = 0;
    for (const sample of recent) {
      for (const name of queryNames) {
        const value = sample.values[name];
        if (!value) continue;
        if (value.error) errors += 1;
        if (Number.isFinite(value.ms)) latencies.push(value.ms);
      }
    }
    if (!latencies.length) return { average: null, errors };
    return {
      average: latencies.reduce((sum, value) => sum + value, 0) / latencies.length,
      errors,
    };
  }

  function renderHero(now) {
    const { average, errors } = averageAndErrors(now);
    el.errorCount.textContent = String(errors);
    if (average == null) {
      el.averageLatency.textContent = "--";
      el.averageLatency.className = "average unknown";
      return;
    }
    el.averageLatency.textContent = average >= 100 ? Math.round(average).toString() : average.toFixed(1);
    el.averageLatency.className = `average ${average > 100 ? "slow" : average >= 10 ? "medium" : "fast"}`;
  }

  function chartGeometry() {
    const rect = el.canvas.getBoundingClientRect();
    const ratio = window.devicePixelRatio || 1;
    const width = Math.max(300, Math.floor(rect.width * ratio));
    const height = Math.max(180, Math.floor(rect.height * ratio));
    if (el.canvas.width !== width || el.canvas.height !== height) {
      el.canvas.width = width;
      el.canvas.height = height;
    }
    return { ctx: el.canvas.getContext("2d"), width, height, ratio };
  }

  function renderChart(now) {
    const { ctx, width, height, ratio } = chartGeometry();
    ctx.clearRect(0, 0, width, height);
    ctx.save();
    ctx.scale(ratio, ratio);

    const w = width / ratio;
    const h = height / ratio;
    const pad = { left: 62, right: 22, top: 22, bottom: 34 };
    const plotW = w - pad.left - pad.right;
    const plotH = h - pad.top - pad.bottom;
    const x0 = now - chartWindowMs;

    let maxMs = 10;
    for (const sample of state.samples) {
      for (const name of queryNames) {
        const value = sample.values[name];
        if (value && Number.isFinite(value.ms)) maxMs = Math.max(maxMs, value.ms);
      }
    }
    const yMin = 0.1;
    const yMax = Math.pow(10, Math.ceil(Math.log10(maxMs * 1.25)));
    const minLog = Math.log10(yMin);
    const maxLog = Math.log10(yMax);

    const xFor = (time) => pad.left + ((time - x0) / chartWindowMs) * plotW;
    const yFor = (ms) => {
      const clamped = Math.max(yMin, Math.min(yMax, ms));
      return pad.top + (1 - (Math.log10(clamped) - minLog) / (maxLog - minLog)) * plotH;
    };

    ctx.fillStyle = "rgba(8, 13, 22, 0.42)";
    ctx.fillRect(pad.left, pad.top, plotW, plotH);

    ctx.font = "12px ui-monospace, SFMono-Regular, Menlo, monospace";
    ctx.textBaseline = "middle";
    const tickValues = [0.1, 1, 10, 100, 1000, 3000].filter((tick) => tick <= yMax);
    for (const tick of tickValues) {
      const y = yFor(tick);
      ctx.strokeStyle = tick === 100 ? "rgba(255,79,104,0.32)" : "rgba(136,160,190,0.16)";
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(pad.left, y);
      ctx.lineTo(w - pad.right, y);
      ctx.stroke();
      ctx.fillStyle = "rgba(157,175,198,0.82)";
      ctx.fillText(`${tick}ms`, 8, y);
    }

    ctx.strokeStyle = "rgba(136,160,190,0.14)";
    for (let seconds = 0; seconds <= 120; seconds += 30) {
      const x = xFor(now - seconds * 1000);
      ctx.beginPath();
      ctx.moveTo(x, pad.top);
      ctx.lineTo(x, h - pad.bottom);
      ctx.stroke();
      ctx.fillStyle = "rgba(157,175,198,0.68)";
      ctx.fillText(seconds === 0 ? "now" : `-${seconds}s`, x - 14, h - 18);
    }

    for (const [markerIndex, marker] of state.markers.entries()) {
      if (marker.t < x0) continue;
      const x = xFor(marker.t);
      ctx.strokeStyle = "rgba(93,242,198,0.76)";
      ctx.lineWidth = 2;
      ctx.setLineDash([7, 5]);
      ctx.beginPath();
      ctx.moveTo(x, pad.top);
      ctx.lineTo(x, h - pad.bottom);
      ctx.stroke();
      ctx.setLineDash([]);
      ctx.fillStyle = "#5df2c6";
      ctx.font = "bold 12px Inter, system-ui, sans-serif";
      const label = `+ ${marker.label}`;
      const labelWidth = ctx.measureText(label).width;
      const labelX = x + 8 + labelWidth > w - pad.right ? x - labelWidth - 8 : x + 8;
      ctx.fillText(label, Math.max(pad.left + 4, labelX), pad.top + 12 + markerIndex * 17);
    }

    for (const name of queryNames) {
      const meta = queryMeta[name];
      ctx.strokeStyle = meta.color;
      ctx.lineWidth = 2.4;
      ctx.shadowColor = meta.color;
      ctx.shadowBlur = 5;
      ctx.beginPath();
      let started = false;
      let previousTime = null;
      for (const sample of state.samples) {
        if (previousTime != null && sample.t - previousTime > 5000) started = false;
        previousTime = sample.t;
        const value = sample.values[name];
        if (!value || !Number.isFinite(value.ms)) continue;
        const x = xFor(sample.t);
        const y = yFor(value.ms);
        if (!started) {
          ctx.moveTo(x, y);
          started = true;
        } else {
          ctx.lineTo(x, y);
        }
      }
      ctx.stroke();
      ctx.shadowBlur = 0;

      ctx.fillStyle = meta.color;
      for (const [index, sample] of state.samples.entries()) {
        const value = sample.values[name];
        if (!value || !Number.isFinite(value.ms)) continue;
        const previous = state.samples[index - 1];
        const next = state.samples[index + 1];
        const connected = (previous && sample.t - previous.t <= 5000) ||
          (next && next.t - sample.t <= 5000);
        if (connected) continue;
        ctx.beginPath();
        ctx.arc(xFor(sample.t), yFor(value.ms), 2.2, 0, Math.PI * 2);
        ctx.fill();
      }
    }

    ctx.strokeStyle = "rgba(175,197,222,0.42)";
    ctx.lineWidth = 1;
    ctx.strokeRect(pad.left, pad.top, plotW, plotH);
    ctx.restore();
  }

  function renderIndexes(indexes, now) {
    indexes = indexes.filter(Boolean);
    if (!indexes.length) {
      el.indexList.innerHTML = '<li class="empty-state">No indexes returned yet.</li>';
      return;
    }
    el.indexList.innerHTML = indexes.map((idx) => {
      const firstSeen = state.indexFirstSeen[idx.indexname];
      const isNew = firstSeen && now - firstSeen < 30000;
      return `<li class="${isNew ? "new" : ""}">${isNew ? '<span class="new-badge">NEW</span>' : ""}${escapeHtml(shortIndexDefinition(idx.indexdef))}<br><span class="muted">${escapeHtml(idx.indexname)}</span></li>`;
    }).join("");
  }

  function renderStatements(statements) {
    statements = statements.filter(Boolean);
    if (!statements.length) {
      el.statementList.innerHTML = '<li class="empty-state">pg_stat_statements has no demo queries yet.</li>';
      return;
    }
    el.statementList.innerHTML = statements.map((statement) => `
      <li>
        <code>${escapeHtml(statement.query)}</code>
        <div class="statement-meta">
          <span>${Number(statement.calls).toLocaleString()} calls</span>
          <span>mean ${Number(statement.mean_exec_time).toFixed(1)} ms</span>
        </div>
      </li>
    `).join("");
  }

  function renderOrderPanel(data) {
    const orderHistory = data.queries.find((query) => query.name === "order_history");
    if (!orderHistory) return;
    el.orderSpinner.classList.add("done");
    el.orderTiming.textContent = orderHistory.error
      ? orderHistory.error
      : `loaded in ${Math.round(orderHistory.ms)} ms`;
    el.orderCustomer.textContent = `customer ${data.parameters.customerId.toLocaleString()} · random sample`;
    if (orderHistory.error || !orderHistory.rows.length) {
      el.orderRows.innerHTML = `<tr><td colspan="4" class="muted">${orderHistory.error ? "Query timed out or failed" : "No rows found"}</td></tr>`;
      return;
    }
    el.orderRows.innerHTML = orderHistory.rows.slice(0, 4).map((row) => `
      <tr>
        <td>#${Number(row.id).toLocaleString()}</td>
        <td><span class="status ${escapeHtml(row.status)}">${escapeHtml(row.status)}</span></td>
        <td>$${Number(row.total).toFixed(2)}</td>
        <td>${formatDate(row.created_at)}</td>
      </tr>
    `).join("");
  }

  function render(now = Date.now()) {
    prune(now);
    renderHero(now);
    renderChart(now);
    if (state.latest) {
      renderIndexes(state.latest.indexes || [], now);
      renderStatements(state.latest.statements || []);
    }
  }

  async function poll() {
    if (state.inflight || document.hidden || state.stopped || location.hash === "#summary") return;
    if (Date.now() - state.startedAt > maxPollingMs) {
      state.stopped = true;
      el.resumeOverlay.hidden = false;
      setConnection("paused");
      return;
    }
    if (!configured()) {
      setConnection("config.js not configured", true);
      return;
    }

    state.inflight = true;
    el.orderSpinner.classList.remove("done");
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 7000);
    try {
      const response = await fetch(config.functionUrl, {
        method: "GET",
        signal: controller.signal,
        headers: {
          apikey: config.anonKey,
          Authorization: `Bearer ${config.anonKey}`,
        },
      });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const data = await response.json();
      const now = Date.now();
      state.latest = data;
      discoverIndexes(data.indexes || [], now);
      const point = { t: now, values: {} };
      for (const query of data.queries || []) {
        point.values[query.name] = { ms: Number(query.ms), error: query.error };
      }
      state.samples.push(point);
      setConnection("live");
      renderOrderPanel(data);
      render(now);
    } catch (error) {
      setConnection(error.name === "AbortError" ? "function timeout" : "connection error", true);
    } finally {
      clearTimeout(timeout);
      state.inflight = false;
    }
  }

  async function renderSummary() {
    try {
      const response = await fetch("./results.json", { cache: "no-store" });
      if (!response.ok) throw new Error("results.json not found");
      const results = await response.json();
      el.summaryGenerated.textContent = results.generatedAt
        ? `Measured ${new Date(results.generatedAt).toLocaleString()}`
        : "Measurement pending";
      if (!results.queries || !results.queries.length) {
        el.summaryCards.innerHTML = '<div class="empty-state">results.json has not been filled yet. Run the measurement step first.</div>';
        el.summaryPgbench.textContent = "pgbench results pending.";
        return;
      }
      el.summaryCards.innerHTML = results.queries.map((query) => `
        <article class="summary-card">
          <h2>${escapeHtml(query.label)}</h2>
          <div class="summary-number">${Number(query.speedup).toFixed(1)}</div>
          <div class="before-after">
            <span>before<strong>${formatMs(query.beforeMedianMs)}</strong></span>
            <span>after<strong>${formatMs(query.afterMedianMs)}</strong></span>
          </div>
        </article>
      `).join("");
      const before = results.pgbench?.before;
      const after = results.pgbench?.after;
      el.summaryPgbench.textContent = before && after
        ? `pgbench: ${before.latencyMs} ms / ${before.tps} tps before → ${after.latencyMs} ms / ${after.tps} tps after`
        : "pgbench results pending.";
    } catch (error) {
      el.summaryGenerated.textContent = "Measurement pending";
      el.summaryCards.innerHTML = '<div class="empty-state">results.json has not been written yet.</div>';
      el.summaryPgbench.textContent = "pgbench results pending.";
    }
  }

  function route() {
    const summary = location.hash === "#summary";
    el.dashboard.hidden = summary;
    el.summaryView.hidden = !summary;
    if (summary) renderSummary();
  }

  function formatMs(value) {
    const number = Number(value);
    if (number >= 100) return `${Math.round(number)} ms`;
    if (number < 1) return `${number.toFixed(3)} ms`;
    return `${number.toFixed(1)} ms`;
  }

  function formatDate(value) {
    const date = new Date(value);
    if (Number.isNaN(date.getTime())) return "--";
    return date.toLocaleDateString(undefined, { month: "short", day: "numeric", year: "numeric" });
  }

  function escapeHtml(value) {
    return String(value).replace(/[&<>"]/g, (char) => ({
      "&": "&amp;",
      "<": "&lt;",
      ">": "&gt;",
      '"': "&quot;",
    }[char]));
  }

  el.resumeButton.addEventListener("click", () => {
    state.startedAt = Date.now();
    state.stopped = false;
    el.resumeOverlay.hidden = true;
    setConnection("live");
  });
  window.addEventListener("hashchange", route);
  window.addEventListener("resize", () => render());
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) poll();
  });

  route();
  render();
  poll();
  setInterval(poll, 1000);
  setInterval(() => render(), 1000);
})();
