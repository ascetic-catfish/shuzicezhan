extends Node3D
## 校园馆门厅北立面钟表：按系统本地时间驱动时/分/秒三针。
## 表盘在本地 XY 平面，+Z 朝观众；旋转表针以 -Z 为顺时针方向。

var _hour_hand: Node3D
var _minute_hand: Node3D
var _second_hand: Node3D


func _ready() -> void:
	_hour_hand = get_node_or_null("HourHand") as Node3D
	_minute_hand = get_node_or_null("MinuteHand") as Node3D
	_second_hand = get_node_or_null("SecondHand") as Node3D
	_sync_hands()


func _process(_delta: float) -> void:
	_sync_hands()


func _sync_hands() -> void:
	if _hour_hand == null or _minute_hand == null or _second_hand == null:
		return
	var now := Time.get_time_dict_from_system()
	var hours := float(int(now.get("hour", 0)) % 12)
	var minutes := float(now.get("minute", 0))
	var seconds := float(now.get("second", 0)) + float(Time.get_ticks_msec() % 1000) / 1000.0
	var hour_angle := (hours + minutes / 60.0 + seconds / 3600.0) / 12.0 * TAU
	var minute_angle := (minutes + seconds / 60.0) / 60.0 * TAU
	var second_angle := seconds / 60.0 * TAU
	_hour_hand.rotation.z = -hour_angle
	_minute_hand.rotation.z = -minute_angle
	_second_hand.rotation.z = -second_angle
