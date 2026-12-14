import { deepStrictEqual, equal, match } from "node:assert/strict";
import { test } from "node:test";
import { createForecast } from "./forecast.mjs";

const time = Date.parse("2026-12-14T06:42:00Z");

function forecastResponse(expires) {
    return new Response(JSON.stringify({ properties: { timeseries: [{
        time: "2026-12-14T07:00:00Z", data: { instant: { details: { air_temperature: 6.1 } } },
    }] } }), { headers: { expires: new Date(expires).toUTCString(), "last-modified": new Date(time).toUTCString() } });
}

test("rejects extra coordinate precision and coalesces requests through upstream expiry", async () => {
    let calls = 0;
    let now = time;
    const forecast = createForecast({
        userAgent: "BookWave test (test@example.invalid)", clock: () => now,
        request: async (url, options) => {
            calls += 1;
            match(url, /compact\?lat=58\.97&lon=5\.73$/);
            match(options.headers["User-Agent"], /^BookWave test/);
            return forecastResponse(time + 5_400_000);
        },
    });
    equal((await forecast("58.971", "5.73")).status, 400);
    const expected = { status: 200, body: { v: 1, temperatureC: 6, asOf: time / 1000 } };
    deepStrictEqual(await Promise.all([forecast("58.97", "5.73"), forecast("58.97", "5.73")]), [expected, expected]);
    now += 4_000_000;
    deepStrictEqual(await forecast("58.97", "5.73"), expected);
    equal(calls, 1);
});

test("revalidates Last-Modified and honors a server retry interval", async () => {
    let now = time;
    let calls = 0;
    const forecast = createForecast({
        userAgent: "BookWave test", clock: () => now, request: async (_url, options) => {
            calls += 1;
            if (calls === 1) return forecastResponse(time + 3_600_000);
            equal(options.headers["If-Modified-Since"], new Date(time).toUTCString());
            return new Response(null, { status: 429, headers: { "retry-after": "7200" } });
        },
    });
    equal((await forecast("58.97", "5.73")).status, 200);
    now += 3_700_000;
    equal((await forecast("58.97", "5.73")).status, 200);
    now += 4_000_000;
    equal((await forecast("58.97", "5.73")).status, 503);
    equal(calls, 2);
});
