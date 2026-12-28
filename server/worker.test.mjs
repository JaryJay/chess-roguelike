import assert from "node:assert/strict";
import { test } from "node:test";
import { createEnv } from "./local.mjs";
import worker from "./worker.mjs";

const EVENT = {
	run_id: "0123456789abcdef0123456789abcdef",
	seq: 0,
	name: "run_started",
	version: "0.4.0",
	platform: "Android",
	debug: false,
	data: { faction: "monarchy" },
};

async function post(env, body, path = "/events") {
	const response = await worker.fetch(new Request(`https://example.com${path}`, {
		method: "POST",
		headers: { "CF-Connecting-IP": "203.0.113.7" },
		body: typeof body === "string" ? body : JSON.stringify(body),
	}), env);
	return response.status;
}

const rows = (env) => env.sqlite.prepare("SELECT * FROM events ORDER BY seq").all();

test("stores events with only the day", async () => {
	const env = createEnv();
	assert.equal(await post(env, { events: [EVENT, { ...EVENT, seq: 1, name: "run_ended" }] }), 204);
	const [first, second] = rows(env);
	assert.match(first.day, /^\d{4}-\d{2}-\d{2}$/);
	assert.deepEqual(JSON.parse(first.data), EVENT.data);
	assert.equal(second.name, "run_ended");
});

test("never stores the address", async () => {
	const env = createEnv();
	await post(env, { events: [EVENT] });
	assert.ok(!JSON.stringify(rows(env)).includes("203.0.113.7"));
});

test("ignores repeated events", async () => {
	const env = createEnv();
	await post(env, { events: [EVENT] });
	assert.equal(await post(env, { events: [EVENT, { ...EVENT, seq: 1 }] }), 204);
	assert.equal(rows(env).length, 2);
});

test("rejects bad requests without storing anything", async () => {
	const env = createEnv();
	const bad = [
		{ run_id: "Jay" }, { seq: -1 }, { seq: "0" }, { name: "other" }, { version: "" },
		{ platform: "x".repeat(33) }, { debug: 1 }, { data: [] }, { data: { a: "x".repeat(2000) } },
	];
	for (const change of bad) {
		assert.equal(await post(env, { events: [EVENT, { ...EVENT, ...change }] }), 400, JSON.stringify(change));
	}
	for (const body of ["", "null", "{}", { events: [] }, { events: [null] }, { events: Array(51).fill(EVENT) }]) {
		assert.equal(await post(env, body), 400);
	}
	assert.equal(await post(env, "x".repeat(100_001)), 413);
	assert.equal(await post(env, { events: [EVENT] }, "/"), 404);
	assert.equal((await worker.fetch(new Request("https://example.com/events"), env)).status, 405);
	assert.equal(rows(env).length, 0);
});

test("limits the request rate", async () => {
	const env = createEnv();
	env.RATE_LIMITER.limit = async () => ({ success: false });
	assert.equal(await post(env, { events: [EVENT] }), 429);
	assert.equal(rows(env).length, 0);
});

test("deletes events after two years", async () => {
	const env = createEnv();
	await post(env, { events: [0, 1, 2].map((seq) => ({ ...EVENT, seq })) });
	const age = env.sqlite.prepare("UPDATE events SET day = date('now', ?, ?) WHERE seq = ?");
	age.run("-2 years", "+0 days", 1);
	age.run("-2 years", "-1 days", 2);
	await worker.scheduled({}, env);
	assert.deepEqual(rows(env).map((row) => row.seq), [0, 1]);
});
