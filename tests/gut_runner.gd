extends Node
## Startet alle GUT-Tests (res://tests/unit/) aus einer Szene heraus: tests/gut_runner.tscn im Editor mit F6 starten.
## Alternativ über die Kommandozeile: godot --headless -s addons/gut/gut_cmdln.gd

func _ready() -> void:
	var cfg = load("res://addons/gut/gut_config.gd").new()
	cfg.load_options("res://.gutconfig.json")
	var runner = load("res://addons/gut/gui/GutRunner.tscn").instantiate()
	runner.set_gut_config(cfg)
	add_child(runner)
	runner.run_tests()
