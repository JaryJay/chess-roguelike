@abstract class_name AchievementStore extends Node

## Everything the player has done so far according to the store, by achievement ID.
## Emitted after every sign-in.
signal progress_loaded(progress: Dictionary[String, int])
## The player asked for the store's own screen, but isn't signed in
signal open_failed(message: String)

var display_name: String
var signed_in := false

@abstract func start() -> void

@abstract func report(achievement: Achievement, progress: int) -> void

## Shows the store's own achievements screen, after signing in if needed
@abstract func open() -> void
