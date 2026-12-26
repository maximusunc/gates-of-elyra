class_name RecoveryWordsPanel
extends CozySheet
## A small card holding just your recovery words (RecoveryWordsBox): opened from the newcomer's "Keep it
## safe" card. The Devices sheet has the same piece inside it. Modal, so a stray tap can't lose the words
## in the one moment they can be read.


func _build() -> void:
	width = 320.0
	modal = true
	eyebrow("Keep it safe")
	heading("Your six words")
	body.add_child(RecoveryWordsBox.new())
	var done := CozySheet.pill("Done", close, false, 10)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(done)
