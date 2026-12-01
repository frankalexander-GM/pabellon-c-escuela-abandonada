extends CanvasLayer

@onready var counter: Label = $Root/Counter


func _ready() -> void:
	GameManager.item_collected.connect(_on_item_collected)
	GameManager.all_items_collected.connect(_on_all_items_collected)
	counter.text = "CINTAS 0 / %d" % GameManager.TOTAL


func _on_item_collected(_item_id: String, collected: int, total: int) -> void:
	counter.text = "CINTAS %d / %d" % [collected, total]


func _on_all_items_collected() -> void:
	counter.text = "TODAS LAS CINTAS RECOGIDAS"
	counter.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
