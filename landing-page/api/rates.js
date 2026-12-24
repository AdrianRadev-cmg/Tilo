/**
 * CDN-cached FX rates for Tilo.
 *
 * Vercel Root Directory for tilotravel.app is `landing-page/`, so this file
 * is served at https://tilotravel.app/api/rates.
 *
 * Cache-Control keeps origin fetches to at most once per hour across all users.
 * Optional env: OPEN_EXCHANGE_RATES_APP_ID (hourly Open Exchange Rates).
 * Without it, ExchangeRate-API open access is used (no key, commercial use OK).
 */

const CACHE_CONTROL = "public, s-maxage=3600, stale-while-revalidate=86400";

function setCORS(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Accept");
}

function compactRates(rawRates) {
  const rates = { USD: 1 };
  if (!rawRates || typeof rawRates !== "object") {
    return rates;
  }

  for (const [code, value] of Object.entries(rawRates)) {
    const numeric = typeof value === "number" ? value : Number(value);
    if (typeof code === "string" && code.length >= 3 && Number.isFinite(numeric) && numeric > 0) {
      rates[code.toUpperCase()] = numeric;
    }
  }

  return rates;
}

async function fetchJSON(url) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);

  try {
    const response = await fetch(url, {
      method: "GET",
      headers: { Accept: "application/json" },
      signal: controller.signal,
    });

    if (!response.ok) {
      throw new Error(`Upstream HTTP ${response.status}`);
    }

    return await response.json();
  } finally {
    clearTimeout(timeout);
  }
}

async function fetchOpenExchangeRates(appId) {
  const payload = await fetchJSON(
    `https://openexchangerates.org/api/latest.json?app_id=${encodeURIComponent(appId)}`
  );

  if (!payload || payload.base !== "USD" || !payload.rates) {
    throw new Error("Open Exchange Rates returned an unexpected payload");
  }

  const timestamp = Number(payload.timestamp);
  return {
    base: "USD",
    timestamp: Number.isFinite(timestamp) ? timestamp : Math.floor(Date.now() / 1000),
    source: "openexchangerates",
    rates: compactRates(payload.rates),
  };
}

async function fetchExchangeRateAPI() {
  const payload = await fetchJSON("https://open.er-api.com/v6/latest/USD");

  if (!payload || payload.result !== "success" || !payload.rates) {
    throw new Error("ExchangeRate-API returned an unexpected payload");
  }

  const timestamp = Number(payload.time_last_update_unix);
  return {
    base: "USD",
    timestamp: Number.isFinite(timestamp) ? timestamp : Math.floor(Date.now() / 1000),
    source: "exchangerate-api",
    rates: compactRates(payload.rates),
  };
}

async function loadRates() {
  const appId = process.env.OPEN_EXCHANGE_RATES_APP_ID;

  if (appId) {
    try {
      return await fetchOpenExchangeRates(appId);
    } catch (error) {
      console.error("Open Exchange Rates failed, falling back to ExchangeRate-API", error);
    }
  }

  return fetchExchangeRateAPI();
}

module.exports = async function handler(req, res) {
  setCORS(res);

  if (req.method === "OPTIONS") {
    res.setHeader("Cache-Control", "no-store");
    res.status(204).end();
    return;
  }

  if (req.method !== "GET") {
    res.setHeader("Allow", "GET, OPTIONS");
    res.setHeader("Cache-Control", "no-store");
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  try {
    const payload = await loadRates();
    if (!payload.rates || Object.keys(payload.rates).length < 2) {
      res.setHeader("Cache-Control", "no-store");
      res.status(502).json({ error: "Unable to load exchange rates" });
      return;
    }

    res.setHeader("Cache-Control", CACHE_CONTROL);
    res.status(200).json(payload);
  } catch (error) {
    console.error("Failed to load exchange rates", error);
    res.setHeader("Cache-Control", "no-store");
    res.status(502).json({ error: "Unable to load exchange rates" });
  }
};
