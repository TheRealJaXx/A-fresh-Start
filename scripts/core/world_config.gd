class_name WorldConfig
extends RefCounted

const WORLD_SIZE := Vector2(3200.0, 2400.0)
const WORLD_CENTER := Vector2(1600.0, 1200.0)
const PLAYABLE_MARGIN := 140.0

const MIN_ZOOM := 0.55
const MAX_ZOOM := 1.85
const DEFAULT_ZOOM := 1.0

const TAP_SLOP_PX := 16.0
const SAVE_PATH := "user://fresh_start_save.json"

const STARTING_COINS := 30
# Maximum build duration for top-tier buildings: 2 hours (7200 seconds).
const MAX_BUILD_TIME_SEC := 7200.0


static func format_duration(seconds: float) -> String:
	var total := maxi(0, int(ceilf(seconds)))
	var hours := total / 3600
	var mins := (total % 3600) / 60
	var secs := total % 60
	if hours > 0:
		if mins > 0:
			return "%dh %dm" % [hours, mins]
		return "%dh" % hours
	if mins > 0:
		if secs > 0:
			return "%dm %ds" % [mins, secs]
		return "%dm" % mins
	return "%ds" % secs
