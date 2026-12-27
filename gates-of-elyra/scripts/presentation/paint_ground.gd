class_name PaintGround
extends Node2D
## The floor of a PAINTED world (the Vale): grass, trodden earth and water, all in one shader over one quad
## (assets/vale_ground.gdshader), from pictures tools/vale_wood/ground.py has painted beforehand. A world asks for it with a
## "ground" entity whose render is "paint"; WorldArt then puts this node under everything in place of its own floor, paths and water.
##
## Entity keys: "tiles", the folder that holds grass.png, deep.png, earth.png, bed.png, map.png (what lies where) and light.png
## (the sun and the lamps). The two maps cover the world's bounds exactly.
##
## Cost: one quad; `material` has two numbers the world's director turns with the light ("evening", "gold").

const MARGIN := 300.0
const SHADER := preload("res://assets/vale_ground.gdshader")

var _rect := Rect2()


static func wanted(style: ArtStyle) -> bool:
	return String(style.entity("ground").get("render", "")) == "paint"


func build(bounds: Rect2, style: ArtStyle) -> void:
	show_behind_parent = true
	_rect = bounds.grow(MARGIN)
	var dir := String(style.entity("ground")["tiles"])
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for n in ["grass", "deep", "earth", "bed", "map"]:
		m.set_shader_parameter(n, load(dir + n + ".png"))
	m.set_shader_parameter("light_map", load(dir + "light.png"))
	m.set_shader_parameter("map_rect", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
	material = m
	queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)
