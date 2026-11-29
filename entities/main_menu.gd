extends Control

## Tela inicial do jogo. Os botoes ja estao desenhados na arte de fundo; aqui
## ficam apenas areas clicaveis transparentes posicionadas por cima deles, com
## destaque de hover/foco para o mouse e o teclado.

const LevelSelect := preload("res://entities/level_select.gd")
const INTRO_SCENE := "res://entities/intro.tscn"
const WEB_QUIT_JS := """
(() => {
	if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
	const canvas = document.getElementById('canvas');
	if (canvas) canvas.style.display = 'none';
	const screen = document.createElement('div');
	screen.style.cssText = 'position:fixed;inset:0;display:flex;align-items:center;justify-content:center;background:#050d08;font-family:sans-serif';
	const panel = document.createElement('div');
	panel.style.cssText = 'padding:2rem 3rem;background:#4a290f;border:3px solid #e89424;border-radius:6px;text-align:center;color:#f3ead8';
	const title = document.createElement('div');
	title.textContent = 'Obrigado por jogar Punch!';
	title.style.cssText = 'font-size:2rem;font-weight:bold;color:#ffc957;margin-bottom:0.8rem';
	const hint = document.createElement('div');
	hint.textContent = 'Você já pode fechar esta aba.';
	hint.style.cssText = 'font-size:1.1rem;margin-bottom:1.5rem';
	const again = document.createElement('button');
	again.textContent = 'JOGAR DE NOVO';
	again.style.cssText = 'font-size:1.1rem;font-weight:bold;padding:0.6rem 1.8rem;color:#f3ead8;background:#1f3821;border:2px solid #e89424;border-radius:4px;cursor:pointer';
	again.onclick = () => location.reload();
	panel.append(title, hint, again);
	screen.append(panel);
	document.body.append(screen);
	window.close();
})();
"""
const KEY_LABELS := {
	&"left": "Mover esquerda",
	&"right": "Mover direita",
	&"jump": "Pular",
	&"attack": "Atacar",
	&"interact": "Resgatar",
	&"roll": "Rolar",
}

var key_buttons: Dictionary = {}
var rebinding_action: StringName = &""

@onready var main_buttons: Control = $Frame/Background/Buttons
@onready var play_button: Button = $Frame/Background/Buttons/PlayButton
@onready var settings_button: Button = $Frame/Background/Buttons/SettingsButton
@onready var settings_overlay: Panel = $SettingsOverlay
@onready var volume_slider: HSlider = $SettingsOverlay/Center/Panel/Margin/VBox/VolumeRow/VolumeSlider
@onready var volume_value: Label = $SettingsOverlay/Center/Panel/Margin/VBox/VolumeRow/VolumeValue
@onready var fullscreen_check: CheckButton = $SettingsOverlay/Center/Panel/Margin/VBox/FullscreenCheck
@onready var play_overlay: Panel = $PlayOverlay
@onready var mode_panel: PanelContainer = $PlayOverlay/Center/ModePanel
@onready var new_game_button: Button = $PlayOverlay/Center/ModePanel/Margin/VBox/NewGameButton
@onready var saved_game_button: Button = $PlayOverlay/Center/ModePanel/Margin/VBox/SavedGameButton
@onready var save_info: Label = $PlayOverlay/Center/ModePanel/Margin/VBox/SaveInfo
@onready var confirm_panel: PanelContainer = $PlayOverlay/Center/ConfirmPanel
@onready var confirm_cancel_button: Button = $PlayOverlay/Center/ConfirmPanel/Margin/VBox/CancelButton
@onready var level_select: LevelSelect = $PlayOverlay/Center/LevelSelect

var previous_scale_aspect := Window.CONTENT_SCALE_ASPECT_KEEP


func _enter_tree() -> void:
	# O jogo trava a proporcao em 400x208 e cria tarjas nas bordas; o menu usa a
	# janela inteira para a arte ocupar o maximo de pixels reais possivel.
	previous_scale_aspect = get_tree().root.content_scale_aspect
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND


func _exit_tree() -> void:
	get_tree().root.content_scale_aspect = previous_scale_aspect


func _ready() -> void:
	get_tree().paused = false
	SettingsManager.fullscreen_synced.connect(sync_settings_controls)
	sync_settings_controls()
	_build_key_buttons()
	if GameMenu.open_level_select:
		GameMenu.open_level_select = false
		show_level_select()
	else:
		show_main()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	if settings_overlay.visible or (play_overlay.visible and mode_panel.visible):
		show_main()
	elif play_overlay.visible:
		show_play_menu()
	else:
		return
	get_viewport().set_input_as_handled()


func show_main() -> void:
	settings_overlay.hide()
	play_overlay.hide()
	main_buttons.show()
	play_button.grab_focus()


func _build_key_buttons() -> void:
	var vbox: VBoxContainer = $SettingsOverlay/Center/Panel/Margin/VBox
	var keys_box := GridContainer.new()
	keys_box.columns = 2
	keys_box.add_theme_constant_override("h_separation", 2)
	keys_box.add_theme_constant_override("v_separation", 2)
	vbox.add_child(keys_box)
	vbox.move_child(keys_box, $SettingsOverlay/Center/Panel/Margin/VBox/ControlsTitle.get_index() + 1)
	for action in SettingsManager.KEY_ACTIONS:
		var button := Button.new()
		button.add_theme_font_size_override("font_size", 8)
		button.custom_minimum_size = Vector2(0, 16)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_key_button_pressed.bind(action))
		keys_box.add_child(button)
		key_buttons[action] = button
	$SettingsOverlay/Center/Panel/Margin/VBox/Controls.hide()
	_refresh_key_buttons()


func _refresh_key_buttons() -> void:
	for action in key_buttons:
		key_buttons[action].text = "%s: %s" % [KEY_LABELS[action], OS.get_keycode_string(SettingsManager.get_key(action))]


func _on_key_button_pressed(action: StringName) -> void:
	rebinding_action = action
	key_buttons[action].text = "%s: pressione uma tecla" % KEY_LABELS[action]


func _input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if rebinding_action == &"" or key_event == null or not key_event.pressed or key_event.echo:
		return
	get_viewport().set_input_as_handled()
	if key_event.physical_keycode != KEY_ESCAPE:
		SettingsManager.set_key(rebinding_action, key_event.physical_keycode)
	rebinding_action = &""
	_refresh_key_buttons()


func show_settings() -> void:
	sync_settings_controls()
	main_buttons.hide()
	play_overlay.hide()
	settings_overlay.show()
	volume_slider.grab_focus()


func show_play_menu() -> void:
	show_play_panel(mode_panel)

	var has_save := SaveManager.has_save
	saved_game_button.disabled = not has_save
	saved_game_button.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE
	if has_save:
		save_info.text = "Jogo salvo: %d de %d fases liberadas." % [
			SaveManager.get_unlocked_count(),
			SaveManager.get_level_count(),
		]
		saved_game_button.grab_focus()
	else:
		save_info.text = "Nenhum jogo salvo ainda."
		new_game_button.grab_focus()


func show_new_game_confirmation() -> void:
	show_play_panel(confirm_panel)
	confirm_cancel_button.grab_focus()


func show_level_select() -> void:
	show_play_panel(level_select)
	level_select.open()


func show_play_panel(panel: Control) -> void:
	main_buttons.hide()
	settings_overlay.hide()
	play_overlay.show()
	for candidate: Control in [mode_panel, confirm_panel, level_select]:
		candidate.visible = candidate == panel


func start_new_game() -> void:
	SaveManager.start_new_game()
	get_tree().change_scene_to_file(INTRO_SCENE)


func sync_settings_controls() -> void:
	volume_slider.set_value_no_signal(SettingsManager.master_volume * 100.0)
	volume_value.text = "%d%%" % roundi(SettingsManager.master_volume * 100.0)
	fullscreen_check.set_pressed_no_signal(SettingsManager.fullscreen)


func _on_play_button_pressed() -> void:
	show_play_menu()


func _on_new_game_button_pressed() -> void:
	if SaveManager.has_progress():
		show_new_game_confirmation()
	else:
		start_new_game()


func _on_saved_game_button_pressed() -> void:
	show_level_select()


func _on_confirm_new_game_button_pressed() -> void:
	start_new_game()


func _on_confirm_cancel_button_pressed() -> void:
	show_play_menu()
	new_game_button.grab_focus()


func _on_play_back_button_pressed() -> void:
	show_main()


func _on_level_select_back_requested() -> void:
	show_play_menu()


func _on_settings_button_pressed() -> void:
	show_settings()


func _on_quit_button_pressed() -> void:
	if OS.has_feature("web"):
		$MenuMusic.stop()
		JavaScriptBridge.eval(WEB_QUIT_JS)
	get_tree().quit()


func _on_volume_slider_value_changed(value: float) -> void:
	SettingsManager.set_master_volume(value / 100.0)
	volume_value.text = "%d%%" % roundi(value)


func _on_fullscreen_check_toggled(toggled_on: bool) -> void:
	SettingsManager.set_fullscreen(toggled_on)


func _on_back_button_pressed() -> void:
	show_main()
	settings_button.grab_focus()
