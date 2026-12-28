CREATE TABLE IF NOT EXISTS events (
	run_id TEXT NOT NULL,
	seq INTEGER NOT NULL,
	name TEXT NOT NULL,
	-- Only the day, so that runs can't be matched to someone by the exact time
	day TEXT NOT NULL DEFAULT (date('now')),
	version TEXT NOT NULL,
	platform TEXT NOT NULL,
	debug INTEGER NOT NULL,
	data TEXT NOT NULL,
	-- The game can send an event twice, after a lost response or when a run is resumed
	PRIMARY KEY (run_id, seq)
) WITHOUT ROWID;
