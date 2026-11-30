class_name Sfx
extends Node
## 효과음. main이 하나 만들어 두고, 어디서든 Sfx.play("kill")처럼 부른다.
## 소리 파일: res://audio/sfx/<이름>.ogg 또는 .wav (ogg가 있으면 ogg 우선).
## 직접 만든 소리로 바꾸려면 같은 이름으로 audio/sfx/에 넣으면 된다. 지금 파일은 tools/make_sfx.py로 만든 임시음.

## 이름: [음량 dB, 같은 소리를 다시 낼 수 있는 최소 간격(초), 음높이 흔들림]
const SOUNDS := {
	"kill": [-10.0, 0.045, 0.12],   # 적 처치. 자주 나니까 작게, 간격을 두고, 음높이를 조금씩 바꾼다
	"hit": [-13.0, 0.035, 0.15],    # 적이 맞음 "퍽". 화면 안, 넉백 있는 타격만
	"crit": [-8.0, 0.06, 0.08],     # 치명타 "깡"
	"boom": [-7.0, 0.08, 0.1],      # 큰 폭발 "쿵"
	"levelup": [-4.0, 0.2, 0.0],    # 레벨업 카드가 뜰 때
	"dash": [-6.0, 0.05, 0.06],     # 킬비 대시
	"boss": [-2.0, 1.0, 0.0],       # 보스 등장
	"warn": [-9.0, 0.25, 0.08],     # 잡몹 돌진 예고(화면 안 적만)
	"hurt": [-6.0, 0.15, 0.05],     # 킬비가 맞음
	"parry": [-3.0, 0.04, 0.03],    # 패링 성공 "팅"
	"tell": [-8.0, 0.1, 0.0],
	"land": [0.0, 0.5, 0.0],        # 보스 착지 쿵       # 보스 연격 시작 예고
}
const VOICES := 16 # 동시에 날 수 있는 소리 수

static var _inst: Sfx = null

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS # 레벨업 화면(일시정지) 중에도 소리가 나게
	for id in SOUNDS:
		for ext in ["ogg", "wav"]:
			var path := "res://audio/sfx/%s.%s" % [id, ext]
			if ResourceLoader.exists(path):
				_streams[id] = load(path)
				break
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


static func play(id: String) -> void:
	if _inst != null:
		_inst._play(id)


func _play(id: String) -> void:
	var stream: AudioStream = _streams.get(id)
	if stream == null:
		return
	var cfg: Array = SOUNDS[id]
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(id, -99.0)) < cfg[1]:
		return
	_last[id] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = cfg[0]
	p.pitch_scale = 1.0 + randf_range(-cfg[2], cfg[2])
	p.play()
