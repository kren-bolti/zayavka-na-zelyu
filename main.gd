extends Control

const Story = preload("res://scripts/story.gd")
const SAVE_PATH = "user://zelya_save_v1_0.json"
const LEGACY_SAVE_PATH = "user://zelya_save_v03.json"
const OLDER_SAVE_PATH = "user://zelya_save_v02.json"

var scenes: Array = []
var scene_index := 0
var trust := {"dyrkich": 0, "sava": 0, "lesha": 0}
var evidence: Array[String] = []
var selected_evidence: Array[String] = []
var current_data: Dictionary = {}
var page := "menu"
var settings := {"fullscreen": false, "text_speed": 1.0}
var root_layer: Control
var music_volume := 0.65
var sfx_volume := 0.8
var discovered_endings: Array[String] = []
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var last_saved_label := ""
var playtime_seconds := 0.0
var pause_layer: CanvasLayer

func _ready() -> void:
    scenes = Story.CHAPTER_ONE + Story.EXTRA_CHAPTERS
    _setup_audio()
    _load_settings()
    _apply_audio_settings()
    _show_menu()

func _process(delta: float) -> void:
    if page == "game":
        playtime_seconds += delta

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        if page == "game":
            _show_pause()
        elif page == "pause":
            _resume_game()
        elif page != "menu":
            _show_menu()
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed("ui_accept") and page == "game":
        var choices = current_data.get("choices", [])
        if choices.size() == 1:
            _choose(choices[0])
            get_viewport().set_input_as_handled()

func _setup_audio() -> void:
    music_player = AudioStreamPlayer.new()
    music_player.bus = "Music"
    var music_stream := load("res://assets/audio/ambient_drone.wav") as AudioStreamWAV
    if music_stream != null:
        music_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    music_player.stream = music_stream
    music_player.volume_db = -17.0
    add_child(music_player)
    music_player.play()
    sfx_player = AudioStreamPlayer.new()
    sfx_player.bus = "SFX"
    add_child(sfx_player)

func _play_sfx(file_name: String = "phone_tone") -> void:
    if sfx_player == null:
        return
    var stream = load("res://assets/audio/" + file_name + ".wav")
    if stream:
        sfx_player.stream = stream
        sfx_player.play()

func _load_settings() -> void:
    if not FileAccess.file_exists("user://zelya_settings.json"):
        return
    var file = FileAccess.open("user://zelya_settings.json", FileAccess.READ)
    if file == null:
        return
    var data = JSON.parse_string(file.get_as_text())
    if data is Dictionary:
        music_volume = clampf(float(data.get("music", music_volume)), 0.0, 1.0)
        sfx_volume = clampf(float(data.get("sfx", sfx_volume)), 0.0, 1.0)
        settings.fullscreen = bool(data.get("fullscreen", false))
        _apply_audio_settings()
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func _save_settings() -> void:
    var file = FileAccess.open("user://zelya_settings.json", FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify({"music": music_volume, "sfx": sfx_volume, "fullscreen": settings.fullscreen}))

func _apply_audio_settings() -> void:
    var music_bus := AudioServer.get_bus_index("Music")
    var sfx_bus := AudioServer.get_bus_index("SFX")
    if music_bus >= 0:
        AudioServer.set_bus_volume_db(music_bus, linear_to_db(maxf(music_volume, 0.001)))
    if sfx_bus >= 0:
        AudioServer.set_bus_volume_db(sfx_bus, linear_to_db(maxf(sfx_volume, 0.001)))

func _clear() -> void:
    for child in get_children():
        if child != music_player and child != sfx_player:
            child.queue_free()

func _style(fill: Color, line: Color = Color(0.48, 0.49, 0.51)) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = fill
    s.border_color = line
    s.set_border_width_all(1)
    s.set_corner_radius_all(4)
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 10
    s.content_margin_bottom = 10
    return s

func _label(value: String, size: int = 20, color: Color = Color(0.91, 0.91, 0.90)) -> Label:
    var l := Label.new()
    l.text = value
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l

func _button(value: String, action: Callable, min_height: int = 48) -> Button:
    var b := Button.new()
    b.text = value
    b.custom_minimum_size = Vector2(0, min_height)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.add_theme_font_size_override("font_size", 18)
    b.add_theme_color_override("font_color", Color(0.94, 0.94, 0.92))
    b.add_theme_stylebox_override("normal", _style(Color(0.075, 0.08, 0.09, 0.97)))
    b.add_theme_stylebox_override("hover", _style(Color(0.17, 0.18, 0.19, 1), Color(0.75, 0.75, 0.75)))
    b.pressed.connect(func():
        _play_sfx("step")
        action.call()
    )
    return b

func _background(file_name: String, alpha: float = 0.60) -> void:
    var bg := TextureRect.new()
    bg.texture = load("res://assets/backgrounds/" + file_name + ".jpg")
    bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var shade := ColorRect.new()
    shade.color = Color(0.015, 0.018, 0.023, alpha)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

func _show_menu() -> void:
    page = "menu"
    _clear()
    _background("school_hall", 0.68)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var box := VBoxContainer.new()
    box.custom_minimum_size = Vector2( minf(540.0, get_viewport_rect().size.x - 48.0), 0)
    box.add_theme_constant_override("separation", 14)
    center.add_child(box)
    var title := _label("ЗАЯВКА НА ЗЕЛЮ", 48, Color(0.94, 0.94, 0.91))
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(title)
    var subtitle := _label("ИСТОРИЯ ОДНОЙ НЕУДАЧНОЙ ШУТКИ", 15, Color(0.68, 0.69, 0.70))
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(subtitle)
    box.add_child(Control.new())
    box.add_child(_button("НОВАЯ ИГРА", _start_new, 58))
    box.add_child(_button("ПРОДОЛЖИТЬ", _continue_game, 58))
    box.add_child(_button("НАСТРОЙКИ", _show_settings, 58))
    box.add_child(_button("ОБ ИГРЕ", _show_credits, 50))
    box.add_child(_button("ВЫХОД", func(): get_tree().quit(), 58))
    var foot := _label("ВЕРСИЯ 1.0  •  ПОЛНАЯ ИСТОРИЯ  •  ПЯТЬ КОНЦОВОК", 13, Color(0.62, 0.63, 0.65))
    foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(foot)

func _start_new() -> void:
    scene_index = 0
    trust = {"dyrkich": 0, "sava": 0, "lesha": 0}
    evidence.clear()
    selected_evidence.clear()
    _save_game()
    _show_scene()

func _continue_game() -> void:
    var path := SAVE_PATH
    if not FileAccess.file_exists(path):
        path = LEGACY_SAVE_PATH if FileAccess.file_exists(LEGACY_SAVE_PATH) else OLDER_SAVE_PATH
    if not FileAccess.file_exists(path):
        _show_overlay("СОХРАНЕНИЕ НЕ НАЙДЕНО", "Начни новую игру — прогресс будет сохраняться автоматически.")
        return
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        _show_overlay("ОШИБКА СОХРАНЕНИЯ", "Не удалось открыть файл сохранения. Начни новую игру или проверь доступ к памяти устройства.")
        return
    var data = JSON.parse_string(f.get_as_text())
    if not (data is Dictionary):
        _show_overlay("ПОВРЕЖДЁННОЕ СОХРАНЕНИЕ", "Файл сохранения не удалось прочитать. Исходный файл не удалён.")
        return
    scene_index = clampi(int(data.get("scene_index", 0)), 0, scenes.size() - 1)
    var saved_trust = data.get("trust", trust)
    if saved_trust is Dictionary:
        trust = {
            "dyrkich": int(saved_trust.get("dyrkich", 0)),
            "sava": int(saved_trust.get("sava", 0)),
            "lesha": int(saved_trust.get("lesha", 0))
        }
    discovered_endings.clear()
    for ending_name in data.get("endings", []):
        discovered_endings.append(str(ending_name))
    evidence.clear()
    for item in data.get("evidence", []):
        var evidence_key := str(item)
        if Story.EVIDENCE.has(evidence_key) and not evidence.has(evidence_key):
            evidence.append(evidence_key)
    playtime_seconds = maxf(0.0, float(data.get("playtime", 0.0)))
    _show_scene()

func _save_game() -> void:
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify({"scene_index": scene_index, "trust": trust, "evidence": evidence, "version": "1.0", "endings": discovered_endings, "playtime": playtime_seconds}))

func _show_scene() -> void:
    page = "game"
    _clear()
    current_data = scenes[clampi(scene_index, 0, scenes.size() - 1)]
    var scene_bg := str(current_data.get("bg", "school_hall"))
    if scene_bg in ["school_hall", "classroom", "school_yard"]:
        _play_sfx("school_roomtone")
    elif scene_bg == "bus_stop":
        _play_sfx("low_hit")
    else:
        _play_sfx("step")
    _background(scene_bg, 0.40)

    var layout := VBoxContainer.new()
    layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layout.add_theme_constant_override("separation", 12)
    layout.add_theme_constant_override("margin_left", 22)
    layout.add_theme_constant_override("margin_right", 22)
    layout.add_theme_constant_override("margin_top", 16)
    layout.add_theme_constant_override("margin_bottom", 18)
    add_child(layout)

    var top := HFlowContainer.new()
    top.add_theme_constant_override("separation", 8)
    layout.add_child(top)
    var chapter_label := _label(_chapter_header(), 14, Color(0.82, 0.82, 0.81))
    chapter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(chapter_label)
    top.add_child(_small_button("ТЕЛЕФОН", _show_phone))
    top.add_child(_small_button("УЛИКИ  %d" % evidence.size(), _show_board))
    top.add_child(_small_button("СОХРАНИТЬ", _save_game))
    top.add_child(_small_button("ПАУЗА", _show_pause))

    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(spacer)

    var compact_layout := get_viewport_rect().size.x < 760.0
    var bottom: BoxContainer = VBoxContainer.new() if compact_layout else HBoxContainer.new()
    bottom.add_theme_constant_override("separation", 10 if compact_layout else 14)
    bottom.custom_minimum_size.y = 0 if compact_layout else 280
    layout.add_child(bottom)

    var portrait := TextureRect.new()
    portrait.custom_minimum_size = Vector2(104, 116) if compact_layout else Vector2(210, 260)
    portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if compact_layout else Control.SIZE_SHRINK_BEGIN
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    var portrait_character := str(current_data.get("portrait", "zelya"))
    var portrait_emotion := str(current_data.get("emotion", _emotion_for_scene(current_data)))
    var emotion_path := "res://assets/portraits/emotions/%s_%s.png" % [portrait_character, portrait_emotion]
    portrait.texture = load(emotion_path)
    if portrait.texture == null:
        portrait.texture = load("res://assets/portraits/" + portrait_character + ".jpg")
    bottom.add_child(portrait)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.add_theme_constant_override("separation", 8)
    if compact_layout:
        var right_scroll := ScrollContainer.new()
        right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
        right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        right_scroll.custom_minimum_size.y = 300
        bottom.add_child(right_scroll)
        right_scroll.add_child(right)
    else:
        bottom.add_child(right)

    var panel := PanelContainer.new()
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel", _style(Color(0.025, 0.03, 0.04, 0.94), Color(0.55, 0.56, 0.57)))
    right.add_child(panel)
    var inner := VBoxContainer.new()
    inner.add_theme_constant_override("separation", 8)
    panel.add_child(inner)
    inner.add_child(_label(str(current_data.get("speaker", "")), 17, Color(0.73, 0.75, 0.77)))
    var dialogue := _label(str(current_data.get("text", "")), 18 if compact_layout else 21, Color(0.95, 0.95, 0.93))
    dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
    inner.add_child(dialogue)

    var choices := current_data.get("choices", [])
    for choice in choices:
        right.add_child(_button(str(choice.get("t", "Дальше")), _choose.bind(choice), 54 if compact_layout else 46))

    if current_data.has("evidence"):
        _collect_evidence(str(current_data.evidence))
    if current_data.has("ending"):
        var ending_name := str(current_data.ending)
        if not discovered_endings.has(ending_name):
            discovered_endings.append(ending_name)
            _save_game()
        right.add_child(_label("КОНЦОВКА: " + ending_name, 19, Color(0.86, 0.86, 0.82)))
        right.add_child(_button("В ГЛАВНОЕ МЕНЮ", _show_menu, 46))
        right.add_child(_button("ПЕРЕИГРАТЬ С НАЧАЛА", _start_new, 42))

func _emotion_for_scene(data: Dictionary) -> String:
    # Deterministic expression selection from the actual scene text and situation.
    # An explicit "emotion" field in story.gd always overrides these rules.
    var text := (str(data.get("text", "")) + " " + str(data.get("speaker", ""))).to_lower()
    var fear_words := ["испуг", "страш", "угроз", "похит", "крик", "удар", "ловуш", "не успел", "молчать", "чужие руки", "не подходи", "боюсь"]
    var anger_words := ["зл", "ненавиж", "почему молчал", "это мало", "не останов", "врё", "врет", "предал", "обман"]
    var sadness_words := ["груст", "одино", "пустота", "исчез", "прости", "вернулся, но", "молчание", "слёз", "потер"]
    var surprise_words := ["вдруг", "неожидан", "не знал", "совпадает", "совпад", "открыл дверь", "на экране", "обрыв", "затемнение", "одиннадцать месяцев"]
    var laugh_words := ["смеш", "шутк", "ха-ха", "улыб", "сме", "прикол"]
    for word in fear_words:
        if text.contains(word):
            return "fear"
    for word in anger_words:
        if text.contains(word):
            return "anger"
    for word in sadness_words:
        if text.contains(word):
            return "sadness"
    for word in surprise_words:
        if text.contains(word):
            return "surprise"
    for word in laugh_words:
        if text.contains(word):
            return "laugh"
    return "calm"


func _chapter_header() -> String:
    if scene_index <= 10:
        return "ГЛАВА 1  /  ПОСЛЕДНЯЯ НОРМАЛЬНАЯ НЕДЕЛЯ"
    if scene_index <= 13:
        return "ГЛАВА 2  /  ПЯТНИЦА, 8:15"
    if scene_index <= 15:
        return "ГЛАВА 3  /  ЧЕЛОВЕК, КОТОРОГО НЕ ЖДАЛИ"
    if scene_index == 16 or scene_index == 18:
        return "ГЛАВА 4  /  ДЫРКИЧ ВСЁ ВИДЕЛ"
    if scene_index <= 22:
        return "ГЛАВА 5  /  САВА ВРЁТ"
    if scene_index <= 26:
        return "ГЛАВА 6  /  ЛЁХА ИСЧЕЗАЕТ"
    if scene_index <= 31:
        return "ГЛАВА 7  /  НАСТОЯЩАЯ ИСТОРИЯ"
    if scene_index <= 33:
        return "ГЛАВА 8  /  ПОСЛЕДНИЙ АДРЕС"
    if scene_index <= 38:
        return "ГЛАВА 9  /  ВСТРЕЧА"
    return "ФИНАЛЬНАЯ ГЛАВА  /  КОНЦОВКА"

func _small_button(value: String, action: Callable) -> Button:
    var b := Button.new()
    b.text = value
    b.custom_minimum_size = Vector2(105, 42)
    b.add_theme_font_size_override("font_size", 13)
    b.pressed.connect(action)
    return b

func _collect_evidence(key: String) -> void:
    if Story.EVIDENCE.has(key) and not evidence.has(key):
        evidence.append(key)
        _save_game()

func _choose(choice: Dictionary) -> void:
    var gate := str(choice.get("gate", ""))
    if gate == "client" and (not evidence.has("linked_number") or not evidence.has("threat_audio") or not evidence.has("storage_photo")):
        _show_overlay("НЕ ХВАТАЕТ ДОКАЗАТЕЛЬСТВ", "Для этой версии нужны совпадение номера, запись угрозы и материалы ячейки. Вернись к доске расследования и сопоставь улики.")
        return
    if gate == "allies" and (int(trust.get("dyrkich", 0)) < 2 or int(trust.get("sava", 0)) < 2 or not evidence.has("dyrkich_statement") or not evidence.has("sava_backup")):
        _show_overlay("ДОВЕРИЕ НЕ ВОССТАНОВЛЕНО", "Особая концовка требует доверия Дыркича и Савы, их показаний и резервной копии переписки.")
        return
    var delta: Dictionary = choice.get("trust", {})
    for person in delta.keys():
        trust[person] = int(trust.get(person, 0)) + int(delta[person])
    var next_index := int(choice.get("next", scene_index + 1))
    if next_index < 0:
        _save_game()
        _show_menu()
        return
    scene_index = clampi(next_index, 0, scenes.size() - 1)
    _save_game()
    _show_scene()

func _show_phone() -> void:
    _play_sfx("phone_tone")
    var phone_text := "ВХОДЯЩИЕ ЗВОНКИ\n\nВторник — неизвестный номер — 00:18\nПятница — неизвестный номер — пропущен\nПозже — повторный вызов Лёше\n\nПЕРЕПИСКА С ЛЁШЕЙ\n«Ты сегодня после уроков свободен? Есть одна идея».\n«Я не знал, что они сделают это с ним…»\n\nСАВА\n«Я думал, это останется просто шуткой».\n\nСОХРАНЁННЫЕ ФАКТЫ: %d" % evidence.size()
    _show_overlay("ТЕЛЕФОН", phone_text)

func _show_board() -> void:
    page = "board"
    _clear()
    _background("abandoned", 0.76)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 24)
    margin.add_theme_constant_override("margin_right", 24)
    margin.add_theme_constant_override("margin_top", 20)
    margin.add_theme_constant_override("margin_bottom", 20)
    add_child(margin)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    margin.add_child(col)
    var head := HBoxContainer.new()
    col.add_child(head)
    var title := _label("ДОСКА РАССЛЕДОВАНИЯ", 27)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(title)
    head.add_child(_small_button("НАЗАД", _show_scene))
    col.add_child(_label("Выбери две улики и попробуй соединить их. Совпадение не всегда означает доказательство.", 15, Color(0.72, 0.73, 0.74)))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(scroll)
    var grid := GridContainer.new()
    grid.columns = 1 if get_viewport_rect().size.x < 520.0 else 2
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(grid)
    for key in evidence:
        var item: Dictionary = Story.EVIDENCE.get(key, {})
        var label := str(item.get("title", key))
        if selected_evidence.has(key):
            label = "✓  " + label
        var card := _button(label + "\n" + str(item.get("desc", "")), _toggle_evidence.bind(key), 92)
        card.add_theme_font_size_override("font_size", 14)
        grid.add_child(card)
    col.add_child(_button("СОЕДИНИТЬ ВЫБРАННЫЕ УЛИКИ", _combine_evidence, 52))
    col.add_child(_label("Найдено: %d / %d    Доверие — Дыркич: %d | Сава: %d | Лёша: %d" % [evidence.size(), Story.EVIDENCE.size(), trust.dyrkich, trust.sava, trust.lesha], 14, Color(0.75, 0.76, 0.77)))
    col.add_child(_label("Открытые концовки: " + (", ".join(discovered_endings) if not discovered_endings.is_empty() else "пока нет"), 13, Color(0.70, 0.71, 0.72)))

func _toggle_evidence(key: String) -> void:
    if selected_evidence.has(key):
        selected_evidence.erase(key)
    elif selected_evidence.size() < 2:
        selected_evidence.append(key)
    _show_board()

func _combine_evidence() -> void:
    if selected_evidence.size() != 2:
        _show_board()
        return
    var pair := selected_evidence.duplicate()
    pair.sort()
    var combo_key := str(pair[0]) + "|" + str(pair[1])
    var result_key := str(Story.COMBINATIONS.get(combo_key, ""))
    selected_evidence.clear()
    if result_key != "" and Story.EVIDENCE.has(result_key) and not evidence.has(result_key):
        evidence.append(result_key)
        _save_game()
        _show_overlay("НОВАЯ ЗАЦЕПКА", str(Story.EVIDENCE[result_key].title) + "\n\n" + str(Story.EVIDENCE[result_key].desc))
    else:
        _show_overlay("СВЯЗЬ НЕ НАЙДЕНА", "Эти две улики пока не дают нового вывода. Попробуй другую пару.")

func _show_overlay(title_text: String, body_text: String) -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.83)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(dim)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(minf(620, get_viewport_rect().size.x - 36), 360)
    panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.04, 0.05, 1), Color(0.65, 0.66, 0.68)))
    center.add_child(panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 16)
    panel.add_child(v)
    v.add_child(_label(title_text, 25))
    var body := _label(body_text, 17, Color(0.83, 0.84, 0.84))
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    v.add_child(body)
    var close := _button("ЗАКРЫТЬ", layer.queue_free, 48)
    v.add_child(close)

func _show_settings() -> void:
    page = "settings"
    _clear()
    _background("zelya_home", 0.72)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var v := VBoxContainer.new()
    v.custom_minimum_size = Vector2(minf(500, get_viewport_rect().size.x - 40), 0)
    v.add_theme_constant_override("separation", 14)
    center.add_child(v)
    v.add_child(_label("НАСТРОЙКИ", 34))
    var full := CheckButton.new()
    full.text = "Полноэкранный режим"
    full.button_pressed = settings.fullscreen
    full.toggled.connect(func(on: bool):
        settings.fullscreen = on
        _save_settings()
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
    )
    v.add_child(full)
    var music_label := _label("Громкость музыки: %d%%" % int(music_volume * 100), 16)
    v.add_child(music_label)
    var music_slider := HSlider.new()
    music_slider.min_value = 0.0
    music_slider.max_value = 1.0
    music_slider.step = 0.05
    music_slider.value = music_volume
    music_slider.value_changed.connect(func(value: float):
        music_volume = value
        music_label.text = "Громкость музыки: %d%%" % int(value * 100)
        var music_bus := AudioServer.get_bus_index("Music")
        if music_bus >= 0:
            AudioServer.set_bus_volume_db(music_bus, linear_to_db(maxf(value, 0.001)))
        _save_settings()
    )
    v.add_child(music_slider)
    var sfx_label := _label("Громкость звуков: %d%%" % int(sfx_volume * 100), 16)
    v.add_child(sfx_label)
    var sfx_slider := HSlider.new()
    sfx_slider.min_value = 0.0
    sfx_slider.max_value = 1.0
    sfx_slider.step = 0.05
    sfx_slider.value = sfx_volume
    sfx_slider.value_changed.connect(func(value: float):
        sfx_volume = value
        sfx_label.text = "Громкость звуков: %d%%" % int(value * 100)
        var sfx_bus := AudioServer.get_bus_index("SFX")
        if sfx_bus >= 0:
            AudioServer.set_bus_volume_db(sfx_bus, linear_to_db(maxf(value, 0.001)))
        _save_settings()
    )
    v.add_child(sfx_slider)
    v.add_child(_button("НАЗАД", _show_menu))


func _show_pause() -> void:
    if page != "game":
        return
    page = "pause"
    pause_layer = CanvasLayer.new()
    add_child(pause_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.0, 0.0, 0.0, 0.86)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_layer.add_child(dim)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    pause_layer.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(minf(520.0, get_viewport_rect().size.x - 40.0), 360.0)
    panel.add_theme_stylebox_override("panel", _style(Color(0.025, 0.03, 0.04, 1.0)))
    center.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 12)
    panel.add_child(box)
    box.add_child(_label("ПАУЗА", 30))
    box.add_child(_button("ПРОДОЛЖИТЬ", _resume_game))
    box.add_child(_button("СОХРАНИТЬ ИГРУ", _save_from_pause))
    box.add_child(_button("ТЕЛЕФОН", _phone_from_pause))
    box.add_child(_button("В ГЛАВНОЕ МЕНЮ", _menu_from_pause))

func _resume_game() -> void:
    if pause_layer != null and is_instance_valid(pause_layer):
        pause_layer.queue_free()
    pause_layer = null
    _show_scene()

func _save_from_pause() -> void:
    _save_game()
    _show_overlay("СОХРАНЕНО", "Текущий прогресс сохранён.")

func _phone_from_pause() -> void:
    _show_overlay("ТЕЛЕФОН", "Новые сообщения и найденные факты сохраняются автоматически.\n\n" + "Найдено материалов: %d" % evidence.size())

func _menu_from_pause() -> void:
    _save_game()
    if pause_layer != null and is_instance_valid(pause_layer):
        pause_layer.queue_free()
    pause_layer = null
    _show_menu()


func _show_credits() -> void:
    page = "credits"
    _clear()
    _background("abandoned", 0.78)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(minf(620.0, get_viewport_rect().size.x - 36.0), 400.0)
    panel.add_theme_stylebox_override("panel", _style(Color(0.025, 0.03, 0.04, 0.96)))
    center.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    panel.add_child(box)
    box.add_child(_label("ЗАЯВКА НА ЗЕЛЮ", 30))
    box.add_child(_label("Мрачная история о дружбе, страхе, ответственности и последствиях одного решения.", 18))
    box.add_child(_label("Версия 1.0\nGodot 4\n\nФоны и портреты: ресурсы проекта.\nЗвуковые эффекты: оригинальные процедурные записи для этой игры.", 15, Color(0.72, 0.74, 0.76)))
    box.add_child(_button("НАЗАД", _show_menu))
