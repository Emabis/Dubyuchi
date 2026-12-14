extends Control

const PANEL_TOP_RATIO: float = 0.715
const PANEL_HEIGHT_RATIO: float = 0.215
const WAVE_CYCLES: float = 3.0
const SCROLL_SPEED: float = 1.80
const PIXEL_SCALE: int = 3
const LETTER_WIDTH: int = 5
const LETTER_HEIGHT: int = 7
const LETTER_GAP: int = 1

const GLYPHS: Dictionary = {
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	" ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"]
}

const PROMPT: String = "PRESS START"
const PANEL_TOP: Color = Color("124b59")
const PANEL_BOTTOM: Color = Color("082f40")
const PANEL_MIDDLE: Color = Color("0d3e4d")
const ECG_GLOW: Color = Color(0.18, 0.96, 1.0, 0.20)
const ECG_MAIN: Color = Color(0.37, 1.0, 1.0, 0.95)
const PROMPT_SHADOW: Color = Color(0.52, 0.21, 0.43, 0.90)
const PROMPT_MAIN: Color = Color(0.96, 1.0, 1.0, 1.0)

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var panel_top: float = size.y * PANEL_TOP_RATIO
	var panel_height: float = size.y * PANEL_HEIGHT_RATIO
	var panel_bottom: float = panel_top + panel_height
	var baseline: float = panel_top + panel_height * 0.42

	# This opaque strip replaces the baked static heartbeat instead of drawing a
	# second waveform on top of it.
	draw_rect(Rect2(0.0, panel_top, size.x, panel_height), PANEL_MIDDLE)
	draw_rect(Rect2(0.0, panel_top, size.x, panel_height * 0.24), PANEL_TOP)
	draw_rect(
		Rect2(0.0, panel_bottom - panel_height * 0.25, size.x, panel_height * 0.25), PANEL_BOTTOM
	)
	draw_line(
		Vector2(0.0, panel_top), Vector2(size.x, panel_top), Color(0.22, 0.82, 0.86, 0.75), 2.0
	)
	draw_line(
		Vector2(0.0, panel_bottom),
		Vector2(size.x, panel_bottom),
		Color(0.04, 0.18, 0.25, 0.95),
		3.0
	)

	var waveform: PackedVector2Array = PackedVector2Array()
	for x_value in range(0, int(size.x) + 4, 4):
		var x: float = float(x_value)
		var phase: float = fposmod(
			(x / maxf(1.0, size.x)) * WAVE_CYCLES - _time * SCROLL_SPEED, 1.0
		)
		var amplitude: float = _pqrst_amplitude(phase)
		waveform.append(Vector2(x, baseline - amplitude))

	draw_polyline(waveform, ECG_GLOW, 10.0, false)
	draw_polyline(waveform, ECG_MAIN, 3.0, false)

	var scanner_x: float = fposmod(_time * 260.0, maxf(1.0, size.x))
	var scanner_phase: float = fposmod(
		(scanner_x / maxf(1.0, size.x)) * WAVE_CYCLES - _time * SCROLL_SPEED, 1.0
	)
	var scanner_y: float = baseline - _pqrst_amplitude(scanner_phase)
	draw_circle(Vector2(scanner_x, scanner_y), 6.0, Color(0.80, 1.0, 1.0, 0.98))

	var prompt_size: Vector2 = _pixel_text_size(PROMPT, PIXEL_SCALE)
	var prompt_origin: Vector2 = Vector2(
		round((size.x - prompt_size.x) * 0.5), panel_top + panel_height * 0.72
	)
	var prompt_pulse: float = 0.72 + 0.28 * sin(_time * 3.0)
	var prompt_color: Color = PROMPT_MAIN
	prompt_color.a = prompt_pulse
	_draw_pixel_text(PROMPT, prompt_origin + Vector2(3.0, 4.0), PIXEL_SCALE, PROMPT_SHADOW)
	_draw_pixel_text(PROMPT, prompt_origin, PIXEL_SCALE, prompt_color)


func _pqrst_amplitude(phase: float) -> float:
	var p_wave: float = _triangle(phase, 0.105, 0.065) * 7.0
	var q_wave: float = _triangle(phase, 0.205, 0.022) * -9.0
	var r_wave: float = _triangle(phase, 0.235, 0.018) * 42.0
	var s_wave: float = _triangle(phase, 0.270, 0.026) * -18.0
	var t_wave: float = _triangle(phase, 0.420, 0.115) * 11.0
	return p_wave + q_wave + r_wave + s_wave + t_wave


func _triangle(value: float, center: float, half_width: float) -> float:
	return maxf(0.0, 1.0 - absf(value - center) / half_width)


func _pixel_text_size(text: String, scale: int) -> Vector2:
	var character_step: int = (LETTER_WIDTH + LETTER_GAP) * scale
	var width: int = maxi(0, text.length() * character_step - LETTER_GAP * scale)
	return Vector2(width, LETTER_HEIGHT * scale)


func _draw_pixel_text(text: String, origin: Vector2, scale: int, color: Color) -> void:
	var cursor_x: float = origin.x
	for character in text:
		var glyph: Array = GLYPHS.get(character, GLYPHS[" "])
		for row in range(LETTER_HEIGHT):
			for column in range(LETTER_WIDTH):
				if glyph[row][column] == "1":
					draw_rect(
						Rect2(cursor_x + column * scale, origin.y + row * scale, scale, scale),
						color
					)
		cursor_x += (LETTER_WIDTH + LETTER_GAP) * scale
