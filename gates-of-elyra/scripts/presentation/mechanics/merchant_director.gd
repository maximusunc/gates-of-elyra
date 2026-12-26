class_name MerchantDirector
extends Node
## The WALLET as we last heard it from the server (pushed on join, and after any reward or sale), which the shops' and the
## carpenter's panels read.

var _balance := 0


func setup() -> void:
	Net.economy_loaded.connect(func(_currency: String, b: int) -> void: _balance = b)


## Adopt a new wallet balance pushed by a server reward elsewhere (hunt / maze / a sale).
func set_balance(b: int) -> void:
	_balance = b


## The wallet as we last heard it from the server.
func balance() -> int:
	return _balance
