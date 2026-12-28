const EVENT_NAMES = new Set(["run_started", "fight_ended", "reward_chosen", "run_ended"]);
const MAX_BODY_LENGTH = 100_000;
const MAX_EVENTS = 50;
const MAX_DATA_LENGTH = 2_000;

export default {
	async fetch(request, env) {
		if (new URL(request.url).pathname !== "/events") return reply(404);
		if (request.method !== "POST") return reply(405);

		// The address is only a rate limiting key, and is never stored
		const ip = request.headers.get("CF-Connecting-IP") ?? "";
		const { success } = await env.RATE_LIMITER.limit({ key: ip });
		if (!success) return reply(429);

		if (Number(request.headers.get("Content-Length")) > MAX_BODY_LENGTH) return reply(413);
		const text = await request.text();
		if (text.length > MAX_BODY_LENGTH) return reply(413);

		let events;
		try {
			events = JSON.parse(text)?.events;
		} catch {
			return reply(400);
		}
		if (!Array.isArray(events) || events.length === 0 || events.length > MAX_EVENTS) return reply(400);
		if (!events.every(isValid)) return reply(400);

		const insert = env.DB.prepare(
			`INSERT INTO events (run_id, seq, name, version, platform, debug, data)
			VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING`,
		);
		await env.DB.batch(events.map((e) => insert.bind(
			e.run_id, e.seq, e.name, e.version, e.platform, e.debug ? 1 : 0, JSON.stringify(e.data),
		)));
		return reply(204);
	},

	// The privacy policy promises this limit
	async scheduled(_controller, env) {
		await env.DB.prepare("DELETE FROM events WHERE day < date('now', '-2 years')").run();
	},
};

function reply(status) {
	return new Response(null, { status });
}

function isValid(e) {
	return isObject(e)
		&& typeof e.run_id === "string" && /^[0-9a-f]{32}$/.test(e.run_id)
		&& Number.isInteger(e.seq) && e.seq >= 0 && e.seq < 10_000
		&& EVENT_NAMES.has(e.name)
		&& isShortString(e.version)
		&& isShortString(e.platform)
		&& typeof e.debug === "boolean"
		&& isObject(e.data) && JSON.stringify(e.data).length <= MAX_DATA_LENGTH;
}

function isObject(value) {
	return typeof value === "object" && value !== null && !Array.isArray(value);
}

function isShortString(value) {
	return typeof value === "string" && value.length > 0 && value.length <= 32;
}
