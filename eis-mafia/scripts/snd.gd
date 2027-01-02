class_name Snd
extends Node3D
# Töne: kurze Geräusche aus einem Vorrat von Spielern, dazu Motoren und Eiswagen-Melodien, die am Wagen hängen.
var lib := {}
var pool: Array = []; var pi := 0
var uip: Array = []; var ui_i := 0
var veh := {}               # Wagen -> {e: Motor, m: Melodie}
var music: AudioStreamPlayer
var s: Sim
func _ready() -> void:
	for f in ResourceLoader.list_directory("res://sounds"):
		if f.ends_with(".wav"): 
			var w: AudioStreamWAV = load("res://sounds/" + f); var n := f.get_basename(); lib[n] = w
			if n in ["engine", "skid", "moped", "siren", "menu"] or n.begins_with("mel_"): w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = int(w.get_length() * w.mix_rate)
	for i in 28: var p := AudioStreamPlayer3D.new(); p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.unit_size = 7; add_child(p); pool.append(p)
	for i in 6: var p := AudioStreamPlayer.new(); add_child(p); uip.append(p)
	music = AudioStreamPlayer.new(); add_child(music)
func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0, maxd := 60.0) -> void:
	var c := get_viewport().get_camera_3d()
	if not lib.has(n) or c == null or c.global_position.distance_squared_to(pos) > maxd * maxd: return
	var p: AudioStreamPlayer3D = pool[pi]; pi = (pi + 1) % pool.size(); p.stream = lib[n]; p.volume_db = db; p.pitch_scale = pitch; p.max_distance = maxd; p.unit_size = clampf(maxd * 0.14, 3, 22); p.global_position = pos; p.play()
func ui(n: String, db := 0.0, pitch := 1.0) -> void:
	if not lib.has(n): return
	var p: AudioStreamPlayer = uip[ui_i]; ui_i = (ui_i + 1) % 6; p.stream = lib[n]; p.volume_db = db; p.pitch_scale = pitch; p.play()
func play_music(n: String, db := -10.0) -> void:
	if n == "": music.stop(); return
	if lib.has(n) and (music.stream != lib[n] or not music.playing): music.stream = lib[n]; music.volume_db = db; music.play()
func update(view: View) -> void:
	var cp := view.cam.global_position; var loud: bool = s.teams_left() <= D.LOUD_N   # wenige Teams: Verkaufsmusik doppelt so weit
	for v in s.vehs:
		var run: bool = not v.dead and (v.seats[0] >= 0 or (v.kind == "cool")); var mel: bool = v.kind == "truck" and not v.dead and not v.sell.is_empty() and v.team >= 0 and v.team < D.N; var near = v.pos.distance_squared_to(cp) < (48000 if loud and mel else 12000)
		if near and (run or mel or (v.kind == "police" and run)):
			if not veh.has(v.id):
				var q := {}; for k in ["e", "m", "d"]: var p := AudioStreamPlayer3D.new(); p.unit_size = 6 if k == "e" else 14; p.max_distance = 70 if k == "e" else 110; add_child(p); q[k] = p
				q.e.stream = lib.get("moped" if v.kind == "moped" else "engine"); veh[v.id] = q
			var q: Dictionary = veh[v.id]; q.e.global_position = v.pos + Vector3(0, 1, 0); q.m.global_position = v.pos + Vector3(0, 3, 0)
			if run and q.e.stream:
				if not q.e.playing: q.e.play(randf())
				var k: float = v.speed() / v.vmax(); q.e.pitch_scale = lerpf(q.e.pitch_scale, 0.75 + fmod(k * 2.4, 1.0) * 0.35 + k * 0.5 + (0.3 if v.boosting else 0.0), 0.15); q.e.volume_db = -13 + k * 7
			elif q.e.playing: q.e.stop()
			# quietschende Reifen
			var sk: float = clampf((v.drift - 2.2) / 5.0, 0, 1) if v.speed() > 3 else 0.0; q.d.global_position = v.pos
			if sk > 0.02:
				if not q.d.playing: q.d.stream = lib.get("skid"); q.d.play(randf() * 0.5)
				q.d.volume_db = lerpf(-26, -5, sqrt(sk)); q.d.pitch_scale = 0.85 + sk * 0.3
			elif q.d.playing: q.d.stop()
			var hot: bool = Time.get_ticks_msec() / 1000.0 < v.get_meta("hot", -99.0) + 7.0; var want := ""
			if mel: want = "mel_%s%s" % [D.FAMS[v.team], "_kampf" if hot else ""]
			elif v.kind == "police": want = "siren"
			q.m.max_distance = 220 if loud and mel else 110; q.m.unit_size = 28 if loud and mel else 14
			if want != "" and lib.has(want):
				if q.m.stream != lib[want] or not q.m.playing: q.m.stream = lib[want]; q.m.play(); q.m.volume_db = -3 if want != "siren" else -12
			elif q.m.playing: q.m.stop()
		elif veh.has(v.id): veh[v.id].e.queue_free(); veh[v.id].m.queue_free(); veh[v.id].d.queue_free(); veh.erase(v.id)
