extends SceneTree
## Look at people as pillow dolls (Dozewood): xvfb-run godot --path . -s tests/look_pillow.gd -- <out dir>
const LOOKS := [{"style":"soft"},{"kind":"person","hair":"curls","hair_color":"#4b3f9e","skin":"#8a5a3c","top":"sweater","top_color":"#8f7ad0","bottom_color":"#5a5a8a"},
	{"kind":"person","hair":"bun","hair_color":"#e0a04a","top":"dress","top_color":"#5fa0a8","scarf":"#e4574e"},{"kind":"critter","skin":"#d8783a","top":"coat","top_color":"#4f6a8a","ear":"cat","tail":"fluffy"},
	{"kind":"dino","skin":"#7fb069","spots":"#c98a5a","tail":"dino"},{"kind":"robot","skin":"#9fb4c4"}]
func _init() -> void:
	_go.call_deferred()
func _go() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var held := []
	for l in LOOKS:
		held.append(PlayerSheets.acquire(PlayerLook.clean(l), "pillow", "others"))
	while PlayerSheets.busy():
		await process_frame
	for i in 3:
		await process_frame
	for i in held.size():
		(held[i].texture as Texture2D).get_image().save_png("%s/s%d.png" % [out, i])
	print("SHEETS ", held[0].plan.columns, " ", held[0].texture.get_size())
	quit()
