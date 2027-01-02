extends "res://tools/playtest.gd"
# Bilder je Schlagzeile: xvfb-run godot --path . --fixed-fps 60 -- --test=news --news=hitze --out=<Ordner>
func run() -> void:
	get_viewport().disable_3d = true; await w(0.6); var k: String = m.autotest.get("news", "")
	if k == "menu": await shot("menue"); get_tree().quit(); return
	m.hud.visible = true; m.play(); await w(2.0); await shot(k + "_zeitung"); await w(6.0); var S: Sim = m.s; var me: Chr = m.me; S.still = true; S.time = 60.0
	var Q: Dictionary = S.city.spots.filter(func(z): return z.d == 1 and S.city.node_dist(z.p) > 24)[0]; var v := S.truck_of(me.team)
	# ein fremder und der eigene Wagen an der Straße, der fremde verkauft oder ist golden
	var e: Veh = S.vehs[S.gold] if S.gold >= 0 else S.truck_of((me.team + 1) % 8); if S.gold >= 0: e.team = (me.team + 1) % 8
	v.pos = Q.p - D.fwd(Q.yaw) * 18.0; v.yaw = Q.yaw; e.pos = Q.p + D.fwd(Q.yaw) * 8.0 - D.right(Q.yaw) * 3.5; e.yaw = Q.yaw + PI - 0.35; S.swap_seat(me, 0); for c in S.chrs: if c.team == e.team and e.seats[0] < 0: S.leave(c) if c.veh >= 0 else null; c.veh = e.id; c.seat = 0; e.seats[0] = c.id
	print("FAHRER ", e.seats, " weitere ", S.vehs.filter(func(q): return q.seats[0] >= 0).size())
	me.pos = Q.p - D.fwd(Q.yaw) * 7.0 + D.right(Q.yaw) * 2.5; m.yaw = Q.yaw; me.yaw = Q.yaw; m.pitch = -0.08; await w(1.2); await shot(k + "_strasse")
	S.enter(me, v, 0) if S.has_method("enter") else m.cmd(["act", "enter", v.id]); await w(0.3); inp({"f": 1.0}); await w(1.0); await shot(k + "_fahren"); m.outview = true; await w(0.6); await shot(k + "_aussen"); inp({})
	m.hud.bigmap = true; await w(0.3); await shot(k + "_karte"); get_tree().quit()
