# Checkrift

A procedurally generated chess dungeon crawler for mobile. Pick a faction, fight across strange boards, and upgrade your army as you go.

Coming soon to Google Play and the App Store. See the [website](https://jaryjay.github.io/chess-roguelike/).

## How a run works

1. Choose a faction (your starting army) and a difficulty.
2. Checkmate the enemy king on a randomly generated board.
3. Pick a reward to change your army, then face a stronger enemy.
4. Every fifth fight is a boss. Beat all three to win the run. The first two also let you pick a relic, which changes the rules for the rest of the run.

After each fight you can step back through it, save it, or share it. Sharing makes a message with the whole game in it, which others can paste under Replays in the main menu. On phones it opens the share menu, with a picture of the final board, using [godot-share](https://github.com/godot-mobile-plugins/godot-share) (MIT). On computers it copies the message.

Hold any piece to see how it moves, or any tile to see what it does. Finished runs are kept under Run History in the main menu, with stats and graphs. There's also a classic mode, played on a standard board.

## Achievements

`achievements.json` lists the achievements, and `backend/achievements/achievement_library.gd` decides when they are earned. They are kept on the device, and also sent to Google Play Games or Game Center if the player is signed in there.

**Google Play** uses [godot-play-game-services](https://github.com/godot-sdk-integrations/godot-play-game-services) (MIT). It's left out of builds if `godot_play_game_services/game_id` in the Android export preset is empty. To add an achievement, create it in the Play Console under Play Games Services and copy its ID into `google_id` in `achievements.json`. Those with a `goal` are incremental, with that many steps. The zips in `store/google_play/` are what the current ones were imported from, including their icons. Importing the same achievement twice would duplicate it, so make a new zip for new ones.

Until Play Games Services is published in the Play Console, only its testers can sign in. The Data safety form [has to cover what Play Games collects](https://developer.android.com/games/pgs/data-collection) before a build with the game ID is released.

**Game Center** uses [godot-ios-plugins](https://github.com/godot-sdk-integrations/godot-ios-plugins) (MIT), built by `tools/build_game_center.sh`. Run that again after moving to another Godot version. In App Store Connect, turn on Game Center for the app and create the achievements, using each `id` in `achievements.json` as the achievement ID.

## Credits

Settings links to a credits screen with the license notices for everything the game is built with. Godot's come from the engine. The rest are in `data/licenses.json`, which `tools/build_licenses.py` writes. When adding a plugin, font or library, add it to that script and run it again. Updating one only needs another run.

## Running

You need [Godot 4.8](https://godotengine.org/). Open `project.godot` in the editor and press Play, or run this from the project folder:

```bash
godot --path .
```

The first time you clone the project, open it in the editor once so Godot can import the assets.

## Tests

Each test is a scene in `tests/`:

```bash
godot --headless --path . res://tests/test_pieces.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_ai.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_run_save.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_run_history.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_replay.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_telemetry.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_relics.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_achievements.tscn -- --quit-after-tests
godot --headless --path . res://tests/test_credits.tscn -- --quit-after-tests
godot --path . res://tests/test_inspect.tscn -- --quit-after-tests
godot --path . res://tests/test_board_feedback.tscn -- --quit-after-tests
godot --path . res://tests/test_moving.tscn -- --quit-after-tests
godot --path . res://tests/test_first_fight.tscn -- --quit-after-tests
godot --path . res://tests/test_run_menus.tscn -- --quit-after-tests
```

`test_inspect`, `test_board_feedback`, `test_moving`, `test_first_fight` and `test_run_menus` simulate touches, so they need a real window and don't work with `--headless`.

## Project layout

| Path | Contents |
| --- | --- |
| `backend/` | Game rules, board generation, rewards and the chess AI |
| `frontend/` | Scenes, UI and visual effects |
| `assets/` | Art and other assets |
| `tests/` | Test scenes, plus previews of the reward screen and relics |
| `tools/` | Scripts that build the piece and relic sprite sheets and the UI frames, the license notices and the Game Center plugin |
| `docs/` | Website and privacy policy |
| `server/` | [Receives the anonymous data](server/README.md) that players agree to share |
| `config.json` | Factions, difficulties, board generation and AI settings |
| `pieces.json` | How each piece moves and what it costs |
| `rewards.json` | Rewards offered between fights |
| `relics.json` | Relics offered after bosses |
| `achievements.json` | Achievements and their Google Play IDs |
| `data/bosses.json` | Boss stats and dialogue |
