const HOUR = 3_600_000;
const MAX_LOCATIONS = 32;
const FORECAST = "https://api.met.no/weatherapi/locationforecast/2.0/compact";

function validCoordinate(value, limit) {
    return typeof value === "string" && /^-?\d{1,3}\.\d{2}$/.test(value) && Math.abs(Number(value)) <= limit;
}

function forecastPoints(payload) {
    const series = payload?.properties?.timeseries;
    if (!Array.isArray(series)) return [];
    return series.map(entry => ({
        time: Date.parse(entry?.time),
        temperature: entry?.data?.instant?.details?.air_temperature,
    })).filter(point => Number.isFinite(point.time) && Number.isFinite(point.temperature)
        && Math.abs(point.temperature) <= 80);
}

export function createForecast({ userAgent, request = fetch, clock = Date.now }) {
    if (typeof userAgent !== "string" || userAgent.trim() === "") {
        throw new Error("Configure a BookWave MET Norway User-Agent with your contact information");
    }
    const cache = new Map();
    const pending = new Map();
    let retryAt = 0;
    let nextRequestAt = 0;

    async function refresh(key, prior) {
        const now = clock();
        if (now < retryAt || now < nextRequestAt) return null;
        nextRequestAt = now + 1000;
        const headers = { "User-Agent": userAgent, Accept: "application/json" };
        if (prior?.modified) headers["If-Modified-Since"] = prior.modified;
        let response;
        try {
            response = await request(FORECAST + "?" + key, {
                headers, redirect: "error", signal: AbortSignal.timeout(8000),
            });
            if (response.status === 429 || response.status === 503) {
                const retry = response.headers.get("retry-after");
                const delay = /^\d+$/.test(retry ?? "") ? now + Number(retry) * 1000 : Date.parse(retry);
                retryAt = Math.max(now + HOUR, Number.isFinite(delay) ? delay : 0);
                return null;
            }
            if (!response.ok && response.status !== 304) return null;
            const points = response.ok ? forecastPoints(await response.json()) : prior?.points;
            if (!points?.length) return null;
            const expires = Date.parse(response.headers.get("expires"));
            const entry = {
                points, expires: Math.max(now + HOUR, Number.isFinite(expires) ? expires : 0),
                modified: response.headers.get("last-modified") ?? prior?.modified, received: now,
            };
            if (!cache.has(key) && cache.size >= MAX_LOCATIONS) cache.delete(cache.keys().next().value);
            cache.set(key, entry);
            return entry;
        } catch {
            return null;
        }
    }

    return async function forecast(lat, lon) {
        if (!validCoordinate(lat, 90) || !validCoordinate(lon, 180)) return { status: 400 };
        const key = new URLSearchParams({ lat, lon }).toString();
        const now = clock();
        let entry = cache.get(key);
        if (!entry || now >= entry.expires) {
            if (!pending.has(key)) {
                pending.set(key, refresh(key, entry).finally(() => pending.delete(key)));
            }
            entry = (await pending.get(key)) ?? entry;
        }
        if (!entry || now - entry.received > 2 * HOUR) return { status: 503 };
        const point = entry.points.reduce((closest, next) =>
            Math.abs(next.time - now) < Math.abs(closest.time - now) ? next : closest);
        if (Math.abs(point.time - now) > 2 * HOUR) return { status: 503 };
        return { status: 200, body: {
            v: 1,
            temperatureC: Math.round(point.temperature),
            asOf: Math.floor(entry.received / 1000),
        } };
    };
}
