extends Node
## Tiny procedural sound manager. Autoloaded as "Sfx".
## All clips are synthesized WAV files in res://assets/sfx.

const SOUND_PATHS := {
	"click": "res://assets/sfx/ui_click.wav",
	"step": "res://assets/sfx/step.wav",
	"cell": "res://assets/sfx/cell.wav",
	"install": "res://assets/sfx/install.wav",
	"hint": "res://assets/sfx/hint.wav",
	"reset": "res://assets/sfx/reset.wav",
	"train": "res://assets/sfx/train.wav",
	"solve": "res://assets/sfx/solve.wav",
	"door": "res://assets/sfx/door.wav",
	"start": "res://assets/sfx/start.wav",
	"ending": "res://assets/sfx/ending.wav",
	"footstep": "res://assets/sfx/footstep.wav",
	"unlock": "res://assets/sfx/unlock.wav",
}

var muted := false
var _streams := {}
var _players: Array = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for key in SOUND_PATHS:
		var path := String(SOUND_PATHS[key])
		if ResourceLoader.exists(path):
			_streams[key] = load(path)


func play(key: String, volume_db: float = -8.0, pitch: float = 1.0) -> void:
	if muted or not _streams.has(key) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func toggle_mute() -> bool:
	muted = not muted
	return muted
