extends WorldKitDirector
## DOZEWOOD's own director: where the wood is sewn out of pillows (its spec asks for that ground), it runs PillowWood. Its many other pieces
## (the fire's company, the chimes, the lamps, the nooks...) have directors of their own.

var _wood: PillowWood = null


func configure(data: Dictionary) -> void:
	var ground := kit.world_art.pillow_ground()
	if ground != null:
		_wood = PillowWood.new()
		kit.scenery.get_parent().add_child(_wood)
		_wood.setup(kit, ground, data)


func update(delta: float) -> void:
	if _wood != null:
		_wood.update(delta)
