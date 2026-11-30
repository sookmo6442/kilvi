class_name Music
extends Node
## 배경 음악. main이 하나 만들어 두고 Music.play_boss() / Music.stop()처럼 부른다.
## 곡 파일: res://audio/bgm/<이름>.wav (지금 보스 곡은 tools/make_sfx.py로 만든 임시곡). 끝나면 처음부터 다시 돈다.

const VOLUME_DB := -8.0
const FADE_IN := 1.5 # 초
const FADE_OUT := 2.0

static var _inst: Music = null

var _p: AudioStreamPlayer
var _target := -80.0
var _fade_speed := 40.0 # dB/초
var _looping := false


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS # 일시정지 중에도 이어서
	_p = AudioStreamPlayer.new()
	add_child(_p)
	_p.finished.connect(func():
		if _looping:
			_p.play())


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


static func play_boss() -> void:
	if _inst != null:
		_inst._play("boss")


static func stop() -> void:
	if _inst != null:
		_inst._target = -80.0
		_inst._fade_speed = (-80.0 - VOLUME_DB) / -FADE_OUT


func _play(id: String) -> void:
	var path := "res://audio/bgm/%s.wav" % id
	if not ResourceLoader.exists(path):
		return
	_p.stream = load(path)
	_p.volume_db = -40.0
	_target = VOLUME_DB
	_fade_speed = (VOLUME_DB + 40.0) / FADE_IN
	_looping = true
	_p.play()


func _process(delta: float) -> void:
	if not _p.playing:
		return
	_p.volume_db = move_toward(_p.volume_db, _target, _fade_speed * delta)
	if _target <= -79.0 and _p.volume_db <= -60.0:
		_looping = false
		_p.stop()
