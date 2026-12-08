extends PanelContainer

@export var isTool = true
@export var selectable = true

var hovering = false
var wasHovering = false

func _ready() -> void:
	if not selectable:
		$Node/DescriptionContainer.position.x += 50
	#$Node/DescriptionContainer.position += global_position

func _input(event: InputEvent) -> void:
	if selectable and get_tree().paused and is_visible_in_tree():
		if hovering and event.is_pressed():
			if event is InputEventKey:
				if (OS.get_keycode_string(event.keycode)).left(1) == str(int((OS.get_keycode_string(event.keycode)))).left(1):
					if isTool:
						Globals.barLayout[int(OS.get_keycode_string(event.keycode)) - 1] = Globals.Tools.keys().find($Label.text) as Globals.Tools
						Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ShapeBar").get_child(int(OS.get_keycode_string(event.keycode)) - 1).get_child(-1).text = "NONE"
						Globals.tool_shapes[Globals.barLayout[int(OS.get_keycode_string(event.keycode)) - 1]] = "NONE"
						
						Globals.camera_ref.updateBar()
					else:
						var compatibilities = Globals.tools_compatibility[Globals.Tools.keys()[(Globals.barLayout[int(OS.get_keycode_string(event.keycode)) - 1])]]
						if compatibilities.has($Label.text) or compatibilities.has("ALL"):
							Globals.tool_shapes[Globals.barLayout[int(OS.get_keycode_string(event.keycode)) - 1]] = $Label.text
							for i in Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ShapeBar").get_children():
								if i.get_child(-1).text == $Label.text:
									i.get_child(-1).text = "NONE"
									Globals.tool_shapes[Globals.barLayout[Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ShapeBar").get_children().find(i)]] = "NONE"
							Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ShapeBar").get_child(int(OS.get_keycode_string(event.keycode)) - 1).get_child(-1).text = $Label.text
							if Globals.baseShape == Globals.ALL_TOOL_SHAPES[$Label.text]:
								Globals.baseShape = {}
							
							Globals.camera_ref.updateBar()
			if event.is_action("mouse1"):
				if isTool:
					@warning_ignore("static_called_on_instance")
					if not Globals.ADDITIONAL_COMPATIBILITIES[$Label.text].is_empty() and Globals.compatibility_chips > 0 and not len(Globals.safe_get(Globals.unlocked_compatibilities,$Label.text,[],true)) >= len(Globals.ADDITIONAL_COMPATIBILITIES[$Label.text]):
						Globals.compatibility_chips -= 1
						if not Globals.unlocked_compatibilities.has($Label.text):
							Globals.unlocked_compatibilities[$Label.text] = []
						var newShape = Globals.ADDITIONAL_COMPATIBILITIES[$Label.text].filter(func(e): return not Globals.unlocked_compatibilities[$Label.text].has(e))[0]
						Globals.tools_compatibility[$Label.text].append(newShape)
						Globals.unlocked_compatibilities[$Label.text].append(newShape)
						%DescriptionLabel.text = Globals.get_description_text($Label.text)
				else:
					Globals.baseShape = Globals.ALL_TOOL_SHAPES[$Label.text]
					for i in Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ShapeBar").get_children():
						if i.get_child(-1).text == $Label.text:
							i.get_child(-1).text = "NONE"
							Globals.tool_shapes[Globals.barLayout[Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ShapeBar").get_children().find(i)]] = "NONE"
			if event.is_action("mouse3"):
				if isTool:
					if Globals.is_archipelago:
						@warning_ignore("static_called_on_instance")
						Globals.compatibility_chips += len(Globals.safe_get(Globals.unlocked_compatibilities,$Label.text,[],true))
						for i in Globals.unlocked_compatibilities[$Label.text]:
							Globals.tools_compatibility[$Label.text].erase(i)
						Globals.unlocked_compatibilities[$Label.text] = []
						%DescriptionLabel.text = Globals.get_description_text($Label.text)
	
	$Label.add_theme_color_override("font_color", Color.WHITE)
	if not hovering:# and not (Input.is_action_pressed("plr_ctrl") and wasHovering):
		if selectable:
			if isTool: 
				if Globals.hoveringTool == $Label.text:
					Globals.hoveringTool = "NONE"
				if Globals.hoveringShape != "NONE":
					if Globals.tools_compatibility[$Label.text].has(Globals.hoveringShape):
						$Label.add_theme_color_override("font_color", Color(1,0,0,1))
					elif Globals.ADDITIONAL_COMPATIBILITIES[$Label.text].has(Globals.hoveringShape):
						$Label.add_theme_color_override("font_color", Color(1,1,0,1))
			else:
				if Globals.hoveringShape == $Label.text:
					Globals.hoveringShape = "NONE"
				if Globals.tools_compatibility[Globals.hoveringTool].has($Label.text):
					$Label.add_theme_color_override("font_color", Color(1,0,0,1))
				elif Globals.ADDITIONAL_COMPATIBILITIES[Globals.hoveringTool].has($Label.text):
					$Label.add_theme_color_override("font_color", Color(1,1,0,1))
		if wasHovering:
			#%DescriptionLabel.text = ""
			$Node.visible = false
	elif is_visible_in_tree():
		$Node.visible = true
		if not wasHovering:
			for i in $Node/DescriptionContainer/MarginContainer/VBoxContainer.get_children():
				if i != %DescriptionLabel:
					i.queue_free()
			
			for i in Globals.get_complex_description($Label.text):
				$Node/DescriptionContainer/MarginContainer/VBoxContainer.add_child(i)
			
			%DescriptionLabel.text = Globals.get_description_text($Label.text)
			if %DescriptionLabel.text == "":
				$Node.visible = false
	wasHovering = hovering
	
	hovering = get_global_rect().has_point(get_global_mouse_position()) #and not Input.is_action_pressed("plr_ctrl")
	if hovering and not wasHovering:
		if selectable:
			if isTool: Globals.hoveringTool = $Label.text
			else: Globals.hoveringShape = $Label.text
		else:
			Globals.hoveringAction = $Label.text
	
	if $Node/DescriptionContainer/MarginContainer/VBoxContainer.has_node("PatternContainer"):
		if event.is_action("plr_copy") and event.is_pressed():
			$Node/DescriptionContainer/MarginContainer/VBoxContainer.get_node("PatternContainer").get_node("CopyButton").pressed.emit()
		if event.is_action("plr_pin") and event.is_pressed():
			$Node/DescriptionContainer/MarginContainer/VBoxContainer.get_node("PatternContainer").get_node("PinButton").pressed.emit()
