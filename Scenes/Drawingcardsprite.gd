extends TextureRect
signal updatedtexture
const Pixel_Size = Vector2i(32,32)
const Drawing_Size = Vector2i(1024,512)
const Grid_Size = Drawing_Size/Pixel_Size
@warning_ignore("integer_division")
@onready var draw_colour : Color

var card_drawing : Image
func _ready():
	texture = DrawableTexture2D.new()
	# Be careful; if the dimensions of the node are not equal to the size set here,
	# our draw call later will seem to happen at the wrong spot.
	texture.setup(Drawing_Size.x, Drawing_Size.y, DrawableTexture2D.DRAWABLE_FORMAT_RGBA8,Color(1.0, 1.0, 1.0, 1.0))

var drawing = false

func _gui_input(event):
	if event is InputEventMouseButton:
		# Mouse click/unclick - start/stop drawing.
		drawing = not drawing
	if event is InputEventMouseMotion and drawing:
		# Calculate rect to center our drawn rectangle on mouse position
		# instead of mouse at top left.
		var draw_position = Vector2i(event.position)/Pixel_Size * Pixel_Size
		var rect = Rect2(draw_position,Pixel_Size)
		texture.blit_rect(rect, null,draw_colour)


func _on_button_pressed() -> void:
	visible = not visible
	if !visible:
		card_drawing = texture.get_image()
		updatedtexture.emit(card_drawing)
