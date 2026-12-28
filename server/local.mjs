// Runs the Worker in plain Node, with SQLite standing in for D1: node local.mjs [database file]

import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { DatabaseSync } from "node:sqlite";
import worker from "./worker.mjs";

export function createEnv(path = ":memory:") {
	const sqlite = new DatabaseSync(path);
	sqlite.exec(readFileSync(new URL("schema.sql", import.meta.url), "utf8"));
	return {
		sqlite,
		DB: {
			prepare: (sql) => statement(sqlite, sql),
			batch: async (statements) => Promise.all(statements.map((s) => s.run())),
		},
		RATE_LIMITER: { limit: async () => ({ success: true }) },
	};
}

function statement(sqlite, sql, values = []) {
	return {
		bind: (...bound) => statement(sqlite, sql, bound),
		run: async () => sqlite.prepare(sql).run(...values),
	};
}

if (import.meta.main) {
	const env = createEnv(process.argv[2]);
	const port = 8787;
	createServer(async (req, res) => {
		const chunks = await req.toArray();
		const body = ["GET", "HEAD"].includes(req.method) ? undefined : Buffer.concat(chunks);
		const response = await worker.fetch(
			new Request(`http://localhost:${port}${req.url}`, { method: req.method, body }), env);
		console.log(req.method, req.url, response.status, body?.toString());
		res.writeHead(response.status).end();
	}).listen(port, "127.0.0.1", () => console.log(`Listening on http://127.0.0.1:${port}/events`));
}
