extends ColorPickerButton
@onready var picker_button: ColorPickerButton = self
func _ready()->void:
	_on_color_picker_button_picker_created()

func _process(_delta):
	%TextureRect.draw_colour = color

func _on_color_picker_button_picker_created() -> void:
	var picker: ColorPicker = picker_button.get_picker()
	picker.presets_visible = false
	picker.color_modes_visible = false
	picker.edit_alpha = false
	picker.sliders_visible = true
	picker.picker_shape = ColorPicker.SHAPE_HSV_WHEEL
	picker.hex_visible = false
	picker.sampler_visible = true


func _on_draw_button_pressed() -> void:
	visible = not visible
