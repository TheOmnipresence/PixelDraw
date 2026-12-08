extends Control


enum Phases {OMNI_FADE_IN, OMNI_FADE_OUT, GAME_START}
var phase = Phases.OMNI_FADE_IN


func _ready() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("mouse1"):
		get_tree().change_scene_to_file("res://Scenes/main_menu.tscn")
	
	match phase:
		Phases.OMNI_FADE_IN:
			if not $Omnipresence.is_playing() and not $Omnipresence.get_meta("played"): 
				$Omnipresence.set_meta("played", true)
				$Omnipresence.play("default")
			if not $Omnipresence.is_playing():
				if $Timer.is_stopped(): $Timer.start()
				await $Timer.timeout
				phase = Phases.OMNI_FADE_OUT
		Phases.OMNI_FADE_OUT:
			$Omnipresence.self_modulate.a -= 0.1
			if $Omnipresence.self_modulate.a <= 0.0:
				if $Timer.is_stopped(): $Timer.start()
				await $Timer.timeout
				phase = Phases.GAME_START
		Phases.GAME_START:
			get_tree().change_scene_to_file("res://Scenes/main_menu.tscn")
