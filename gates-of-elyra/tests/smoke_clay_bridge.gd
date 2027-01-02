extends SceneTree
## Headless smoke test for the Riverbank in clay (tools/riverbank_look/demo): the real World scene over the Brook Bridge's corner. The ground is clay, everybody holds
## each pose for a twelfth of a second while they go on gliding, footprints stay, crowns thin, the ducks go by, and the map of the ropes agrees with the ropes.
##   godot --headless --path . --fixed-fps 60 -s tests/smoke_clay_bridge.gd

var demo: Node
var n := 0
var bad := 0
var poses := {}
var moved := 0
var was := Vector2.ZERO
var ducks := Vector2.ZERO


func _initialize() -> void:
	demo = load("res://tools/riverbank_look/demo/demo.tscn").instantiate()
	root.add_child(demo)


func ok(what: String, yes: bool) -> void:
	print("  %s %s" % ["ok  " if yes else "FAIL", what])
	bad += 0 if yes else 1


func _process(_d: float) -> bool:
	n += 1
	if n < 12:
		return false
	var g: ClayGround = demo.ground()
	var me: PlayerView = demo.world._player
	match n:
		12:
			ok("the ground is clay, with a river", g != null and g.get_node_or_null("River") != null and g.get_node_or_null("Brook") != null)
			for f in ["floor", "things", "ropes", "brook"]:
				ok("the picture " + f, ResourceLoader.exists("res://assets/sprites/clay/%s.png" % f))
			ok("the two of you are clay", String(me.get_meta("redrawn_in", "")) == "clay" and String(demo.world._companion.get_meta("redrawn_in", "")) == "clay")
			var worst := 0.0
			var img: Image = (g.material_for("river").get_shader_parameter("bends") as Texture2D).get_image()
			for b in [44.0, 60.0, 75.0, 100.0, 120.0]:
				for x in range(470, 1110, 7):
					var y := ClayGround.rope(x, b, g.rocks())
					var at := Vector2i(int((x - 410.0) / 2.0), int((y - 20.0) / 2.0))
					if at.y < img.get_height() and img.get_pixelv(at).b > 1.5 and y > ClayGround.bank(x) + 10.0:
						worst = maxf(worst, absf(y + img.get_pixelv(at).r - b))
			ok("the map knows which rope lies where (%.1f px out at most)" % worst, worst < 2.5)
			me.position = Vector2(560, -50)
			ducks = demo.things._family[0][0].position
		120:
			Input.action_press("ui_right")
		150:
			was = me.position
		151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180:
			moved += 1 if me.position != was else 0
			was = me.position
			poses[me.get_meta("posed_for", -1)] = true
			if n == 180:
				ok("you glide every frame (%d of 30)" % moved, moved == 30)
				ok("and take %d poses in half a second" % poses.size(), poses.size() >= 6 and poses.size() <= 8)
		320:
			ok("over the bridge (%.0f)" % me.position.x, me.position.x > 830.0)
			Input.action_release("ui_right")
			ok("your footprints stay (%d)" % demo.things._prints.count(), demo.things._prints.count() > 10)
			ok("the ducks have gone on down the river", demo.things._family[0][0].position.x < ducks.x - 30.0)
			me.position = Vector2(582, -204)
		380:
			ok("a crown thins over you", demo.things._crowns.any(func(c: Array) -> bool: return c[0].modulate.a < 0.5))
			me.position = Vector2(790, -58)
			Input.action_press("ui_up")
		420:
			ok("the bridge's rail holds you (%.0f)" % me.position.y, me.position.y > -69.0)
			Input.action_release("ui_up")
			print("smoke_clay_bridge: %s" % ("PASS" if bad == 0 else "%d FAILED" % bad))
			quit(1 if bad else 0)
	return false
