extends SceneTree

const OUTPUT_DIR: String = "res://assets/audio/sfx"
const SAMPLE_RATE: int = 22050


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))

	_save_wav("sfx_step.wav", _gen_step())
	_save_wav("sfx_jump.wav", _gen_jump())
	_save_wav("sfx_land.wav", _gen_land())
	_save_wav("sfx_pulse_cast.wav", _gen_pulse_cast())
	_save_wav("sfx_pulse_locked.wav", _gen_pulse_locked())
	_save_wav("sfx_water_shock.wav", _gen_water_shock())
	_save_wav("sfx_mob_convert.wav", _gen_mob_convert())
	_save_wav("amb_rain_loop.wav", _gen_rain_loop())
	_save_wav("sfx_laser_charge.wav", _gen_laser_charge())
	_save_wav("sfx_laser_fire.wav", _gen_laser_fire())
	_save_wav("sfx_laser_disable.wav", _gen_laser_disable())
	_save_wav("sfx_interact.wav", _gen_interact())
	_save_wav("sfx_door_open.wav", _gen_door_open())
	_save_wav("sfx_item_pickup.wav", _gen_item_pickup())
	_save_wav("sfx_item_drop.wav", _gen_item_drop())
	_save_wav("sfx_ui_click.wav", _gen_ui_click())
	_save_wav("sfx_guide_beep.wav", _gen_guide_beep())
	_save_wav("sfx_guide_alert.wav", _gen_guide_alert())
	_save_wav("sfx_guide_glitch.wav", _gen_guide_glitch())
	_save_wav("sfx_nexus_tick.wav", _gen_nexus_tick())
	_save_wav("sfx_nexus_betrayal.wav", _gen_nexus_betrayal())
	_save_wav("sfx_nexus_complete.wav", _gen_nexus_complete())
	_save_wav("sfx_boss_hit.wav", _gen_boss_hit())
	_save_wav("sfx_boss_shatter.wav", _gen_boss_shatter())
	_save_wav("sfx_ending_shutdown.wav", _gen_ending_shutdown())
	_save_wav("sfx_ending_obedience.wav", _gen_ending_obedience())
	_save_wav("sfx_ending_crash_popup.wav", _gen_ending_crash_popup())
	_save_wav("sfx_drip_splash.wav", _gen_drip_splash())

	print("[Block5Audio] Generated 28 original 8-bit WAV files in %s." % OUTPUT_DIR)
	quit(0)


# ==============================================================================
# DSP PRIMITIVES (8-bit deterministic oscillators & envelopes)
# ==============================================================================

func _square(phase: float, duty: float = 0.5) -> float:
	var frac: float = phase - floorf(phase)
	return 1.0 if frac < duty else -1.0


func _triangle(phase: float) -> float:
	var frac: float = phase - floorf(phase)
	return 4.0 * absf(frac - 0.5) - 1.0


func _quantize_8bit(sample: float, levels: float = 28.0) -> float:
	return clampf(roundf(sample * levels) / levels, -1.0, 1.0)


func _declick(samples: PackedFloat32Array, fade_samples: int = 96) -> PackedFloat32Array:
	var n: int = samples.size()
	var k: int = mini(fade_samples, n / 4)
	for i: int in range(k):
		var gain: float = float(i) / float(maxi(k, 1))
		samples[i] *= gain
		samples[n - 1 - i] *= gain
	return samples


# ==============================================================================
# 24 SOUND SYNTHESIZERS
# ==============================================================================

func _gen_step() -> PackedFloat32Array:
	var dur: float = 0.065
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5001
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = float(i) / float(n)
		var env: float = pow(1.0 - u, 2.2)
		var freq: float = lerpf(165.0, 72.0, u)
		phase += freq / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.25)
		var s: float = (0.45 * _triangle(phase) + 0.55 * lp) * env * 0.42
		out[i] = _quantize_8bit(s)
		var _unused: float = t
	return _declick(out, 48)


func _gen_jump() -> PackedFloat32Array:
	var dur: float = 0.16
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(210.0, 560.0, pow(u, 0.72))
		phase += freq / float(SAMPLE_RATE)
		var env: float = (1.0 - u) * minf(u * 16.0, 1.0)
		var s: float = (0.75 * _square(phase, 0.25) + 0.25 * _triangle(phase * 0.5)) * env * 0.48
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_land() -> PackedFloat32Array:
	var dur: float = 0.095
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5003
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(145.0, 52.0, u)
		phase += freq / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var env: float = pow(1.0 - u, 1.9)
		var s: float = (0.65 * _triangle(phase) + 0.35 * lp) * env * 0.55
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_pulse_cast() -> PackedFloat32Array:
	var dur: float = 0.28
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var f1: float = lerpf(640.0, 260.0, u) + sin(u * PI * 6.0) * 55.0
		var f2: float = lerpf(320.0, 880.0, pow(u, 0.65))
		p1 += f1 / float(SAMPLE_RATE)
		p2 += f2 / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.15) * minf(u * 22.0, 1.0)
		var s: float = (0.58 * _square(p1, 0.25) + 0.42 * _triangle(p2)) * env * 0.62
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_pulse_locked() -> PackedFloat32Array:
	var dur: float = 0.22
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var in_beep1: bool = u < 0.38
		var in_beep2: bool = u >= 0.52 and u < 0.94
		var gate: float = 1.0 if (in_beep1 or in_beep2) else 0.0
		var freq: float = 190.0 if in_beep1 else 142.0
		phase += freq / float(SAMPLE_RATE)
		var local_env: float = (1.0 - (u / 0.38)) if in_beep1 else (1.0 - ((u - 0.52) / 0.42)) if in_beep2 else 0.0
		var s: float = _square(phase, 0.5) * gate * clampf(local_env * 1.4, 0.0, 1.0) * 0.48
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_water_shock() -> PackedFloat32Array:
	var dur: float = 0.26
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5006
	var phase: float = 0.0
	var hold_noise: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 6 == 0:
			hold_noise = rng.randf_range(-1.0, 1.0)
		var freq: float = 110.0 + (240.0 if (i / 280) % 2 == 0 else 45.0)
		phase += freq / float(SAMPLE_RATE)
		var stutter: float = 1.0 if ((i / 210) % 3 != 2) else 0.35
		var env: float = pow(1.0 - u, 1.1) * stutter
		var s: float = (0.55 * hold_noise + 0.45 * _square(phase, 0.125)) * env * 0.58
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_mob_convert() -> PackedFloat32Array:
	var dur: float = 0.36
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [392.0, 523.25, 659.25, 783.99]
	var phase: float = 0.0
	var sub: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var idx: int = mini(int(u * float(notes.size())), notes.size() - 1)
		var note_u: float = (u * float(notes.size())) - float(idx)
		var freq: float = notes[idx]
		phase += freq / float(SAMPLE_RATE)
		sub += (freq * 0.5) / float(SAMPLE_RATE)
		var note_env: float = pow(1.0 - note_u * 0.55, 1.2) * (1.0 - u * 0.35)
		var s: float = (0.68 * _square(phase, 0.25) + 0.32 * _triangle(sub)) * note_env * 0.52
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_rain_loop() -> PackedFloat32Array:
	# Seamless 2.0-second filtered rain ambience with periodic crossfade
	var dur: float = 2.0
	var n: int = int(dur * SAMPLE_RATE)
	var raw: PackedFloat32Array = PackedFloat32Array()
	var xfade: int = 2205 # 0.1s wrap crossfade
	raw.resize(n + xfade)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5008
	var lp1: float = 0.0
	var lp2: float = 0.0
	var drop_env: float = 0.0
	var drop_phase: float = 0.0
	var drop_freq: float = 950.0
	for i: int in range(n + xfade):
		var white: float = rng.randf_range(-1.0, 1.0)
		# Band-shaped soft rain hiss (low-passed + subtle high-pass subtraction)
		lp1 = lerpf(lp1, white, 0.24)
		lp2 = lerpf(lp2, lp1, 0.05)
		var rain_band: float = (lp1 - lp2 * 0.65) * 0.34
		if rng.randf() < 0.00055:
			drop_env = rng.randf_range(0.08, 0.18)
			drop_freq = rng.randf_range(780.0, 1450.0)
		var drop_sig: float = 0.0
		if drop_env > 0.001:
			drop_phase += drop_freq / float(SAMPLE_RATE)
			drop_sig = _triangle(drop_phase) * drop_env
			drop_env *= 0.992
		raw[i] = _quantize_8bit(rain_band + drop_sig, 36.0)

	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in range(n):
		if i < xfade:
			var w: float = float(i) / float(xfade)
			out[i] = lerpf(raw[n + i], raw[i], w)
		else:
			out[i] = raw[i]
	return out


func _gen_laser_charge() -> PackedFloat32Array:
	var dur: float = 0.55
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(240.0, 1180.0, pow(u, 1.45))
		phase += freq / float(SAMPLE_RATE)
		var pulse_mod: float = 0.65 + 0.35 * sin(u * PI * 14.0)
		var env: float = lerpf(0.25, 1.0, u) * pulse_mod
		var s: float = _square(phase, 0.25) * env * 0.42
		out[i] = _quantize_8bit(s)
	return _declick(out, 80)


func _gen_laser_fire() -> PackedFloat32Array:
	var dur: float = 0.42
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5010
	var p1: float = 0.0
	var p2: float = 0.0
	var hold_n: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 4 == 0:
			hold_n = rng.randf_range(-1.0, 1.0)
		var f1: float = lerpf(920.0, 180.0, pow(u, 0.6))
		var f2: float = 115.0 + sin(u * PI * 18.0) * 18.0
		p1 += f1 / float(SAMPLE_RATE)
		p2 += f2 / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 0.85)
		var s: float = (0.45 * _square(p1, 0.5) + 0.30 * _square(p2, 0.25) + 0.25 * hold_n) * env * 0.56
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_laser_disable() -> PackedFloat32Array:
	var dur: float = 0.34
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5011
	var phase: float = 0.0
	var hold_n: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 8 == 0:
			hold_n = rng.randf_range(-1.0, 1.0)
		var freq: float = lerpf(620.0, 88.0, pow(u, 0.75))
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.25)
		var s: float = (0.65 * _square(phase, 0.125) + 0.35 * hold_n) * env * 0.54
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_interact() -> PackedFloat32Array:
	var dur: float = 0.11
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = 520.0 if u < 0.45 else 780.0
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.4)
		var s: float = _square(phase, 0.25) * env * 0.45
		out[i] = _quantize_8bit(s)
	return _declick(out, 40)


func _gen_door_open() -> PackedFloat32Array:
	var dur: float = 0.48
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5013
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(85.0, 148.0, u)
		phase += freq / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		var env: float = sin(u * PI) * 0.85 + 0.15 * (1.0 - u)
		var clank: float = 0.45 * _square(phase * 3.0, 0.5) if u > 0.86 else 0.0
		var s: float = (0.55 * _triangle(phase) + 0.45 * lp + clank) * env * 0.58
		out[i] = _quantize_8bit(s)
	return _declick(out, 64)


func _gen_item_pickup() -> PackedFloat32Array:
	var dur: float = 0.28
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [523.25, 659.25, 1046.5]
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var idx: int = mini(int(u * 3.0), 2)
		phase += notes[idx] / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u * 0.6, 1.2)
		var s: float = _square(phase, 0.25) * env * 0.50
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_item_drop() -> PackedFloat32Array:
	var dur: float = 0.16
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(420.0, 175.0, pow(u, 0.8))
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.5)
		var s: float = (0.7 * _triangle(phase) + 0.3 * _square(phase, 0.5)) * env * 0.48
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_ui_click() -> PackedFloat32Array:
	var dur: float = 0.055
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(880.0, 620.0, u)
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 2.0)
		var s: float = _square(phase, 0.25) * env * 0.36
		out[i] = _quantize_8bit(s)
	return _declick(out, 32)


func _gen_guide_beep() -> PackedFloat32Array:
	var dur: float = 0.14
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = 698.46 if u < 0.5 else 880.0
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.2)
		var s: float = _square(phase, 0.25) * env * 0.36
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_guide_alert() -> PackedFloat32Array:
	var dur: float = 0.30
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var step: int = int(u * 4.0)
		var freq: float = 880.0 if (step % 2 == 0) else 622.25
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u * 0.45, 1.1)
		var s: float = _square(phase, 0.5) * env * 0.46
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_guide_glitch() -> PackedFloat32Array:
	var dur: float = 0.28
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5019
	var phase: float = 0.0
	var cur_freq: float = 440.0
	var hold_n: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 360 == 0:
			cur_freq = rng.randf_range(160.0, 1280.0)
		if i % 5 == 0:
			hold_n = rng.randf_range(-1.0, 1.0)
		phase += cur_freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 0.9)
		var s: float = (0.55 * _square(phase, 0.125) + 0.45 * hold_n) * env * 0.48
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_nexus_tick() -> PackedFloat32Array:
	var dur: float = 0.09
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		phase += 1046.5 / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 2.2)
		var s: float = (0.65 * _square(phase, 0.25) + 0.35 * _triangle(phase * 0.5)) * env * 0.42
		out[i] = _quantize_8bit(s)
	return _declick(out, 32)


func _gen_nexus_betrayal() -> PackedFloat32Array:
	var dur: float = 0.62
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5021
	var p1: float = 0.0
	var p2: float = 0.0
	var hold_n: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 7 == 0:
			hold_n = rng.randf_range(-1.0, 1.0)
		var f1: float = lerpf(740.0, 92.0, pow(u, 0.7))
		var f2: float = 110.0 if ((i / 650) % 2 == 0) else 155.56
		p1 += f1 / float(SAMPLE_RATE)
		p2 += f2 / float(SAMPLE_RATE)
		var env: float = (1.0 - u * 0.4) * (1.0 if ((i / 480) % 5 != 4) else 0.45)
		var s: float = (0.42 * _square(p1, 0.5) + 0.33 * _square(p2, 0.25) + 0.25 * hold_n) * env * 0.62
		out[i] = _quantize_8bit(s)
	return _declick(out, 80)


func _gen_nexus_complete() -> PackedFloat32Array:
	var dur: float = 0.78
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var idx: int = mini(int(u * 4.0), 3)
		var freq: float = notes[idx]
		p1 += freq / float(SAMPLE_RATE)
		p2 += (freq * 0.5) / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u * 0.55, 1.1)
		var s: float = (0.55 * _triangle(p1) + 0.45 * _square(p2, 0.25)) * env * 0.55
		out[i] = _quantize_8bit(s)
	return _declick(out, 96)


func _gen_boss_hit() -> PackedFloat32Array:
	var dur: float = 0.20
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5023
	var phase: float = 0.0
	var hold_n: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 5 == 0:
			hold_n = rng.randf_range(-1.0, 1.0)
		var freq: float = lerpf(320.0, 82.0, pow(u, 0.65))
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.35)
		var s: float = (0.58 * _square(phase, 0.5) + 0.42 * hold_n) * env * 0.64
		out[i] = _quantize_8bit(s)
	return _declick(out, 48)


func _gen_boss_shatter() -> PackedFloat32Array:
	var dur: float = 0.56
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5024
	var p1: float = 0.0
	var p2: float = 0.0
	var hold_n: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		if i % 6 == 0:
			hold_n = rng.randf_range(-1.0, 1.0)
		var f1: float = lerpf(580.0, 58.0, pow(u, 0.8))
		var f2: float = lerpf(890.0, 115.0, u)
		p1 += f1 / float(SAMPLE_RATE)
		p2 += f2 / float(SAMPLE_RATE)
		var burst: float = 1.0 if u < 0.22 else pow(1.0 - ((u - 0.22) / 0.78), 1.35)
		var s: float = (0.48 * hold_n + 0.32 * _square(p1, 0.25) + 0.20 * _square(p2, 0.5)) * burst * 0.66
		out[i] = _quantize_8bit(s)
	return _declick(out, 80)


func _gen_ending_shutdown() -> PackedFloat32Array:
	# Ending 1: Somber descending power-down 8-bit chord + CRT collapse hum
	var dur: float = 0.95
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [392.0, 329.63, 261.63, 196.0, 110.0]
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var idx: int = mini(int(u * float(notes.size())), notes.size() - 1)
		var freq: float = notes[idx] * (1.0 - maxf(u - 0.72, 0.0) * 1.4)
		p1 += maxf(freq, 42.0) / float(SAMPLE_RATE)
		p2 += maxf(freq * 0.5, 28.0) / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 0.9) * minf(u * 18.0, 1.0)
		var s: float = (0.62 * _triangle(p1) + 0.38 * _square(p2, 0.25)) * env * 0.58
		out[i] = _quantize_8bit(s)
	return _declick(out, 96)


func _gen_ending_obedience() -> PackedFloat32Array:
	# Ending 2: Cold, uncanny synthetic fanfare for GUIA_OS compliance
	var dur: float = 0.88
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [440.0, 554.37, 659.25, 622.25, 880.0]
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var idx: int = mini(int(u * float(notes.size())), notes.size() - 1)
		var freq: float = notes[idx]
		var detune: float = 1.0 + sin(u * PI * 8.0) * 0.008
		p1 += freq / float(SAMPLE_RATE)
		p2 += (freq * 0.5 * detune) / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u * 0.48, 1.05) * minf(u * 20.0, 1.0)
		var s: float = (0.58 * _square(p1, 0.25) + 0.42 * _square(p2, 0.5)) * env * 0.54
		out[i] = _quantize_8bit(s)
	return _declick(out, 96)


func _gen_ending_crash_popup() -> PackedFloat32Array:
	# Ending 3: Classic critical OS error chord + digital chime
	var dur: float = 0.72
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var chord_root: float = 523.25 if u < 0.28 else 392.0
		p1 += chord_root / float(SAMPLE_RATE)
		p2 += (chord_root * 1.25) / float(SAMPLE_RATE)
		p3 += (chord_root * 1.5) / float(SAMPLE_RATE)
		var gate: float = 1.0 if (u < 0.24 or u >= 0.30) else 0.22
		var env: float = pow(1.0 - u * 0.65, 1.1) * gate
		var s: float = (0.44 * _square(p1, 0.5) + 0.30 * _triangle(p2) + 0.26 * _square(p3, 0.25)) * env * 0.56
		out[i] = _quantize_8bit(s)
	return _declick(out, 80)


func _gen_drip_splash() -> PackedFloat32Array:
	# Short 8-bit water droplet plink/splash for ruins ceiling drips
	var dur: float = 0.14
	var n: int = int(dur * SAMPLE_RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var freq: float = lerpf(420.0, 1280.0, pow(u, 0.55))
		phase += freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - u, 1.9) * minf(u * 25.0, 1.0)
		var s: float = _triangle(phase) * env * 0.42
		out[i] = _quantize_8bit(s)
	return _declick(out, 32)


# ==============================================================================
# RIFF/WAVE 16-BIT PCM WRITER
# ==============================================================================

func _save_wav(file_name: String, samples: PackedFloat32Array) -> void:
	var res_path: String = "%s/%s" % [OUTPUT_DIR, file_name]
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var num_samples: int = samples.size()
	var data_size: int = num_samples * 2
	var file: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open WAV for write: %s" % res_path)
		return

	# RIFF header (44 bytes total)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data_size)
	file.store_buffer("WAVE".to_ascii_buffer())

	# fmt chunk
	file.store_buffer("fmt ".to_ascii_buffer())
	file.store_32(16)            # PCM chunk size
	file.store_16(1)             # AudioFormat = PCM
	file.store_16(1)             # NumChannels = Mono
	file.store_32(SAMPLE_RATE)   # SampleRate = 22050
	file.store_32(SAMPLE_RATE * 2) # ByteRate
	file.store_16(2)             # BlockAlign
	file.store_16(16)            # BitsPerSample

	# data chunk
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data_size)

	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(data_size)
	for i: int in range(num_samples):
		var clamped: float = clampf(samples[i], -1.0, 1.0)
		var val: int = clampi(int(roundf(clamped * 32767.0)), -32768, 32767)
		pcm.encode_s16(i * 2, val)
	file.store_buffer(pcm)
	file.close()
	print("  [WAV] %s (%d samples, %.2fs)" % [res_path, num_samples, float(num_samples) / float(SAMPLE_RATE)])
