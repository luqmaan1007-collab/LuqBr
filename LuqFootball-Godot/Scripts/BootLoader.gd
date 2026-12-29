extends Control

const MAIN_SCENE := "res://Scenes/Main.tscn"
var load_started := false
var elapsed := 0.0
var status_label: Label
var progress_bar: ProgressBar
var detail_label: Label
var retry_button: Button

func _ready() -> void:
    _build_loading_ui()
    _begin_loading()

func _process(delta: float) -> void:
    elapsed += delta
    if not load_started:
        return
    var progress: Array = []
    var status := ResourceLoader.load_threaded_get_status(MAIN_SCENE, progress)
    if progress_bar != null and not progress.is_empty():
        progress_bar.value = clampf(float(progress[0]) * 100.0, 0.0, 100.0)
    if detail_label != null:
        var dots := ".".repeat(int(elapsed * 2.0) % 4)
        detail_label.text = "PREPARING MATCHDAY" + dots
    if status == ResourceLoader.THREAD_LOAD_LOADED:
        load_started = false
        if progress_bar != null:
            progress_bar.value = 100.0
        status_label.text = "KICKING OFF"
        await get_tree().create_timer(0.25).timeout
        var packed := ResourceLoader.load_threaded_get(MAIN_SCENE) as PackedScene
        if packed == null:
            _show_error("The main scene could not be opened.")
            return
        get_tree().change_scene_to_packed(packed)
    elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
        load_started = false
        _show_error("LuqFootball could not load its main scene. Check the game files and try again.")

func _build_loading_ui() -> void:
    var background := ColorRect.new()
    background.color = Color(0.012, 0.025, 0.043, 1.0)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var center := VBoxContainer.new()
    center.anchor_left = 0.5
    center.anchor_top = 0.5
    center.anchor_right = 0.5
    center.anchor_bottom = 0.5
    center.offset_left = -250
    center.offset_top = -190
    center.offset_right = 250
    center.offset_bottom = 190
    center.add_theme_constant_override("separation", 18)
    add_child(center)

    var logo := TextureRect.new()
    var texture := load("res://Assets/luqfootball_logo.svg") as Texture2D
    if texture != null:
        logo.texture = texture
    logo.custom_minimum_size = Vector2(0, 145)
    logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    center.add_child(logo)

    var title := Label.new()
    title.text = "LUQFOOTBALL"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 38)
    title.add_theme_color_override("font_color", Color(0.91, 1.0, 0.95))
    center.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "EVERY CLUB HAS A STORY"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 13)
    subtitle.add_theme_color_override("font_color", Color(0.40, 0.83, 0.63))
    center.add_child(subtitle)

    progress_bar = ProgressBar.new()
    progress_bar.custom_minimum_size = Vector2(0, 14)
    progress_bar.show_percentage = false
    progress_bar.max_value = 100
    center.add_child(progress_bar)

    detail_label = Label.new()
    detail_label.text = "PREPARING MATCHDAY..."
    detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    detail_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.80))
    center.add_child(detail_label)

    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_color_override("font_color", Color(0.40, 0.83, 0.63))
    center.add_child(status_label)

    retry_button = Button.new()
    retry_button.text = "RETRY LOADING"
    retry_button.visible = false
    retry_button.pressed.connect(_begin_loading)
    center.add_child(retry_button)

func _begin_loading() -> void:
    elapsed = 0.0
    retry_button.visible = false
    status_label.text = "LOADING GAME RESOURCES"
    detail_label.text = "CHECKING THE PITCH AND PLAYERS..."
    progress_bar.value = 0.0
    var error := ResourceLoader.load_threaded_request(MAIN_SCENE, "PackedScene", true)
    if error != OK and error != ERR_BUSY:
        _show_error("Could not start the game loader: " + error_string(error))
        return
    load_started = true

func _show_error(message: String) -> void:
    status_label.text = "LOAD FAILED"
    detail_label.text = message
    retry_button.visible = true
