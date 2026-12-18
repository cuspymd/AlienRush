class_name Sfx
extends Node
## 효과음 재생기. assets/sfx의 WAV(tools/make_sfx.py로 만든다)를 이름으로 재생한다.
## 같은 소리가 한꺼번에 몰리면 시끄럽기만 하므로 소리마다 최소 간격을 두고, 높이를 조금씩 바꿔 단조롭지 않게 한다.

## 이름: [크기(dB), 최소 간격(초), 높이 변화 폭]
const SOUNDS := {
	"shoot_spread": [-16.0, 0.05, 0.06],
	"shoot_laser": [-18.0, 0.05, 0.05],
	"homing": [-15.0, 0.1, 0.08],
	"knife": [-15.0, 0.1, 0.08],
	"knife_hit": [-8.0, 0.1, 0.1],
	"pop": [-11.0, 0.04, 0.18],
	"crunch": [-8.0, 0.06, 0.12],
	"blast": [-5.0, 0.07, 0.1],
	"bomb": [-2.0, 0.2, 0.0],
	"crate_hit": [-13.0, 0.05, 0.05],
	"crate_open": [-6.0, 0.05, 0.03],
	"heal": [-5.0, 0.1, 0.0],
	"pickup": [-6.0, 0.05, 0.03],
	"levelup": [-6.0, 0.1, 0.0],
	"rush": [-5.0, 0.1, 0.0],
	"eat": [-3.0, 0.12, 0.08],
	"crumb": [-7.0, 0.1, 0.12],
	"stun": [-5.0, 0.2, 0.0],
	"wave": [-8.0, 0.2, 0.0],
	"clear": [-5.0, 0.5, 0.0],
	"victory": [-4.0, 0.5, 0.0],
	"gameover": [-4.0, 0.5, 0.0],
}
## 동시에 낼 수 있는 소리 수
const VOICES := 20

var muted := false
## 전체 크기 (0~1, GameTuning.sfx_volume)
var volume := 0.8
## 재생을 요청받은 횟수 (테스트용)
var requests := {}

var _streams := {}
var _last := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for key: String in SOUNDS:
		_streams[key] = load("res://assets/sfx/%s.wav" % key)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


func has_sound(key: String) -> bool:
	return _streams.get(key) is AudioStream


func play(key: String) -> void:
	requests[key] = int(requests.get(key, 0)) + 1
	if muted or volume <= 0.0 or not has_sound(key):
		return
	var spec: Array = SOUNDS[key]
	var now := Time.get_ticks_msec() * 0.001
	if now - float(_last.get(key, -10.0)) < float(spec[1]):
		return
	_last[key] = now
	var voice := _free_voice()
	voice.stream = _streams[key]
	voice.volume_db = float(spec[0]) + linear_to_db(volume)
	var vary: float = spec[2]
	voice.pitch_scale = randf_range(1.0 - vary, 1.0 + vary)
	voice.play()


## 쉬는 재생기를 고르고, 모두 쓰는 중이면 가장 오래전에 쓴 것을 다시 쓴다
func _free_voice() -> AudioStreamPlayer:
	for i in VOICES:
		var voice := _voices[(_next + i) % VOICES]
		if not voice.playing:
			_next = (_next + i + 1) % VOICES
			return voice
	var oldest := _voices[_next]
	_next = (_next + 1) % VOICES
	return oldest
