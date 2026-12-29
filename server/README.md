# Anonymous data

Players can agree to share anonymous data about their runs. The game asks after their first fight, and keeps the data on their device until they answer. It sends it to the Cloudflare Worker in this folder, which stores it in a D1 database and deletes it after two years. Until `URL` is set in `frontend/telemetry.gd`, the game doesn't ask for or send anything.

## Deploying

You need a free [Cloudflare account](https://dash.cloudflare.com/sign-up). Run everything from this folder.

1. Sign in, which opens a browser: `npx wrangler login`
2. Create the database: `npx wrangler d1 create checkrift-telemetry`
3. Put the `database_id` it prints into `wrangler.toml`. If it offers to edit the file for you, decline.
4. Create the table: `npx wrangler d1 execute checkrift-telemetry --remote --file schema.sql`
5. Deploy: `npx wrangler deploy`
6. Set `URL` in `frontend/telemetry.gd` to the address it prints, followed by `/events`

## Running locally

From the project folder, start a local server and point the game at it. This needs Node 24 or newer.

```bash
node server/local.mjs
godot --path . -- --telemetry-url=http://127.0.0.1:8787/events
```

## Reading the data

Events are `run_started`, `fight_ended`, `reward_chosen` and `run_ended`, with their details as JSON in the `data` column. Development builds have `debug` set to 1. `fight` is the fight in progress, or the upcoming one for `reward_chosen`, whose `army` already includes the reward.

Queries can be run in the Cloudflare dashboard, or with `npx wrangler d1 execute checkrift-telemetry --remote --command "..."`. For example, this shows how often each faction wins its fights:

```sql
SELECT data ->> 'faction' AS faction, AVG(data ->> 'result' = 'win') AS win_rate, COUNT(*) AS fights
FROM events WHERE name = 'fight_ended' AND debug = 0 GROUP BY faction;
```

## Tests

```bash
node --test server/worker.test.mjs
```
