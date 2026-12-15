import { createServer } from "node:http";
import { createForecast } from "./forecast.mjs";

const forecast = createForecast({ userAgent: process.env.BOOKWAVE_MET_USER_AGENT });
const server = createServer(async (req, res) => {
    try {
        const url = new URL(req.url, "http://localhost");
        if (req.method !== "GET" || url.pathname !== "/weather") {
            res.writeHead(404).end();
            return;
        }
        const result = await forecast(url.searchParams.get("lat"), url.searchParams.get("lon"));
        res.writeHead(result.status, { "Content-Type": "application/json", "Cache-Control": "no-store" })
            .end(JSON.stringify(result.body ?? {}));
    } catch {
        res.writeHead(400).end();
    }
});
server.listen(Number(process.env.PORT ?? 8781), "127.0.0.1");
