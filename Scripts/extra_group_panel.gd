extends PanelContainer


var link_type: String = "DeathLink"

var group_name: String


#func _process(_delta: float) -> void:
	#for i in 


func get_full_tag() -> String:
	return link_type + group_name


func add_to_list() -> void:
	check_entry()
	Globals.extra_link_groups[link_type].append(group_name)
	if Globals.is_archipelago:
		Archipelago.set_tag(get_full_tag())


func remove_from_list() -> void:
	check_entry()
	Globals.extra_link_groups[link_type].erase(group_name)
	if Globals.is_archipelago:
		Archipelago.set_tag(get_full_tag(), false)


func check_entry() -> void:
	if not Globals.extra_link_groups.has(link_type):
		Globals.extra_link_groups[link_type] = []


func _on_option_button_item_selected(index: int) -> void:
	remove_from_list()
	link_type = $HBoxContainer/OptionButton.get_item_text(index) + "Link"
	add_to_list()


func _on_line_edit_text_submitted(new_text: String) -> void:
	remove_from_list()
	group_name = new_text
	add_to_list()
