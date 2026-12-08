extends GridMap

## Time (in seconds) that popups stay on screen
const POPUP_TIME := 2

## The colors that popup text can have, for every item in [enum PopupTypes]
const POPUP_COLORS = {
	PopupTypes.TOOL:Color(1.0, 0.0, 0.0, 1.0),
	PopupTypes.SHAPE:Color(0.0, 0.0, 1.0, 1.0),
	PopupTypes.ACTION:Color(0.0, 1.0, 0.0, 1.0),
	PopupTypes.OTHER:Color(0.2,0.2,0.2),
	PopupTypes.ARCHIPELAGO_SEND:Color(1,0.735,0,1),
	PopupTypes.ARCHIPELAGO_GOAL:Color(0.73,0.535,0,1),
	PopupTypes.ARCHIPELAGO_DEATHLINK: Color(1.0, 1.0, 0.0, 1.0),
	PopupTypes.STATUS_EFFECT:Color(0.735,0,1,1),
	PopupTypes.BLUEPRINT:Color(0.26, 0.46, 1, 1),
	PopupTypes.NO_DATA:Color(0.6,0,0,1),
}

## The types of popup you cen receive
enum PopupTypes {
	TOOL, ## When you scan a new tool
	SHAPE, ## When you scan a new shape
	ACTION, ## When you scan a new action
	OTHER, ## Other things, or when you scan an action you have already discovered
	ARCHIPELAGO_SEND, ## When you find an Archipelago item
	ARCHIPELAGO_GOAL, ## When you goal in Archipelago
	ARCHIPELAGO_DEATHLINK, ## When you receive a deathlink
	STATUS_EFFECT, ## Unused
	BLUEPRINT,
	NO_DATA,
}

## The last pattern scanned, used for [enum Globals.Tools].STAMPER
var lastScanned = []

## The cells currently lighted from [enum Globals.Tools].BULB
var bulbCells = {}

## The cells currently being mined from [enum Globals.Tools].MC_PICK
var pickaxeCells = []

## If currently mining blocks
var miningBlocks := false

## The center point of the plane
var planeOrigin = Vector3i.ZERO

## Wether terrain is being generated
var generatingTerrain := false

var terrainThread = Thread.new()

var flash_banging = false

func _ready() -> void:
	Globals.grid_ref = self


func _process(_delta: float) -> void:
	if Input.is_action_just_released("mouse1") or Input.is_action_just_released("mouse3"):
		$"../GridMapOutline".clear()
	if Vector3i(local_to_map(Globals.player_ref.position).x,0,local_to_map(Globals.player_ref.position).z) != planeOrigin or Input.is_action_pressed("mouse3") or Input.is_action_pressed("mouse1"):
		planeOrigin = Vector3i(local_to_map(Globals.player_ref.position).x,0,local_to_map(Globals.player_ref.position).z)
		
		if Input.is_action_pressed("mouse3"):
			$"../GridMapOutline".clear()
			for i in heighest_visible_cells(get_shape(planeOrigin,Globals.tool_shapes[Globals.current_tool])):
				i.y += 1
				$"../GridMapOutline".set_cell_item(i,Globals.current_tool)
		elif Input.is_action_pressed("mouse1"):
			$"../GridMapOutline".clear()
			for i in heighest_visible_cells(get_shape(planeOrigin,Globals.baseShape)):
				i.y += 1
				$"../GridMapOutline".set_cell_item(i,0)
	
	if Input.is_action_just_released("mouse3"):
		var cells = get_shape(Vector3i(local_to_map(Globals.player_ref.position).x,0,local_to_map(Globals.player_ref.position).z),Globals.tool_shapes[Globals.current_tool])
		match Globals.current_tool:
			Globals.Tools.VOIDER:
				for i in cells:
					set_cell_item(vector_2_to_3(i),0)
			Globals.Tools.ERASER:
				for i in cells:
					set_cell_item(vector_2_to_3(i),1)
			Globals.Tools.C_GOL:
				var cellValues = {}
				for i in cells:
					var neighborValues = get_shape(vector_2_to_3(i),{"type":Globals.types.RECT,"x":3,"y":3})
					neighborValues = neighborValues.filter(func(e): return e != i)
					neighborValues = neighborValues.map(func(e): return get_cell_item(Vector3i(e.x,0,e.y)))
					neighborValues = neighborValues.filter(func(e): return e == 1)
					if len(neighborValues) < 2:
						cellValues[vector_2_to_3(i)] = 0
					elif len(neighborValues) > 3:
						cellValues[vector_2_to_3(i)] = 0
					elif len(neighborValues) == 3:
						cellValues[vector_2_to_3(i)] = 1
				for i in cellValues:
					set_cell_item(i,cellValues[i])
			Globals.Tools.RAISER:
				for i in cells:
					if get_cell_item(vector_2_to_3(i)) == 1:
						var coords = Vector3i(i.x,clamp(local_to_map(Vector3(0,floor(Globals.player_ref.position.y-1),0)).y,0,20),i.y)
						if get_cell_item(coords) == -1: set_cell_item(coords,2)
			Globals.Tools.LEVELER:
				for i in cells:
					for yLevel in range(1,21):
						if get_cell_item(Vector3i(i.x,yLevel,i.y)) == 2:
							set_cell_item(Vector3i(i.x,yLevel,i.y),-1)
			Globals.Tools.DUSTER:
				for i in cells:
					var neighborValues = get_shape(vector_2_to_3(i),{"type":Globals.types.SQUIRCLE,"x":3,"y":3})
					neighborValues = neighborValues.map(func(e): return get_cell_item(Vector3i(e.x,0,e.y)))
					neighborValues = neighborValues.filter(func(e): return e == 1)
					if len(neighborValues) < 2:
						set_cell_item(vector_2_to_3(i),0)
			Globals.Tools.SHUFFLER:
				var values = []
				for i in cells:
					values.append(get_cell_item(vector_2_to_3(i)))
				values.shuffle()
				for i in range(len(cells)):
					set_cell_item(vector_2_to_3(cells[i]),values[i])
			Globals.Tools.STOPPER:
				for i in get_shape(Vector3i(local_to_map(Globals.player_ref.position).x + (5 if Globals.player_ref.velocity.x >= 10 else (-5 if Globals.player_ref.velocity.x <= -10 else 0)),0,local_to_map(Globals.player_ref.position).z + (5 if Globals.player_ref.velocity.z >= 10 else (-5 if Globals.player_ref.velocity.z <= -10 else 0))),Globals.tool_shapes[Globals.current_tool]):
					if get_cell_item(vector_2_to_3(i)) == 1:
						set_cell_item(Vector3i(i.x,clamp(local_to_map(Vector3(0,ceil(Globals.player_ref.position.y)-1,0)).y,0,Globals.MAX_HEIGHT),i.y),1)
			Globals.Tools.BULB:
				for i in cells:
					bulbCells[vector_2_to_3(i)] = get_cell_item(vector_2_to_3(i))
					set_cell_item(vector_2_to_3(i), 1)
					$BulbTimer.start()
			Globals.Tools.MC_PICK:
				cells = cells.filter(func(e): return get_cell_item(Vector3i(e.x,0,e.y)) == 1)
				pickaxeCells += cells
			Globals.Tools.HOOK:
				cells = cells.map(func(e): return Vector3i(e.x,2,e.y))
				for enemy:Node3D in get_parent().get_children().filter(func(e): return e.is_in_group("enemy")):
					if cells.has(local_to_map(enemy.position)): 
						enemy.velocity = enemy.position.direction_to(Globals.player_ref.position) * 100
						enemy.position.lerp(Globals.player_ref.position,0.99)
			Globals.Tools.BASE_SW:
				hit_enemy(5)
			Globals.Tools.PLACER:
				for i in cells:
					if Globals.mc_blocks <= 0:
						break
					elif get_cell_item(vector_2_to_3(i)) == 0:
						Globals.mc_blocks -= 1
						set_cell_item(vector_2_to_3(i),1)
			Globals.Tools.STAMPER:
				for i in cells:
					if lastScanned.has(Globals.Shape.make_standard(cells)[cells.find(i)]):
						set_cell_item(vector_2_to_3(i),1)
			Globals.Tools.GRAVITATE:
				for enemy: Node3D in get_enemies(cells):
					enemy.get_node("AntigravityTimer").start()
				multiply_attribute("gravity",["*",-1],5)
			Globals.Tools.SUMMON:
				for enemy: Node3D in get_enemies(cells):
					enemy.position.y = 1
			Globals.Tools.TERRAIN:
				build_cells(await height_generation(cells), Vector3.ZERO, false, null, true)
			Globals.Tools.PARALYZER:
				for enemy: Node3D in get_enemies(cells):
					enemy.paralyze(3)
			Globals.Tools.PLATFORM:
				for cell in cells:
					set_cell_item(Vector3i(cell.x,0,cell.y),randi_range(0,1))
			Globals.Tools.PLAGUE:
				var cellValues = {}
				for cell in cells:
					var neighborValues = get_shape(vector_2_to_3(cell),{"type":Globals.types.RECT,"x":3,"y":3})
					neighborValues = neighborValues.filter(func(e): return e != cell)
					neighborValues = neighborValues.map(func(e): return get_cell_item(Vector3i(e.x,0,e.y)))
					neighborValues = neighborValues.filter(func(e): return e == 0)
					cellValues[vector_2_to_3(cell)] = 0 if len(neighborValues) > 3 else get_cell_item(vector_2_to_3(cell))
				for i in cellValues:
					set_cell_item(i,cellValues[i])
			Globals.Tools.MAZER:
				make_maze(roundi(Globals.ALL_TOOL_SHAPES[Globals.tool_shapes[Globals.current_tool]].x / 2.0),Vector3i(roundi(Globals.player_ref.position.x - 1),0,roundi(Globals.player_ref.position.z - 1)))
			Globals.Tools.HOLE:
				for cell in cells:
					set_cell_item(Vector3i(cell.x, 0, cell.y), -1)
	
	if Input.is_action_just_released("mouse1"):
		var result = {}
		for i in get_shape(Vector3i(local_to_map(Globals.player_ref.position).x,0,local_to_map(Globals.player_ref.position).z),Globals.baseShape):
			result[i] = (get_cell_item(vector_2_to_3(i)))
		check_for_shapes(remove_extras(result))
	
	if Input.is_action_just_pressed("mouse2") and Input.is_action_pressed("plr_ctrl"):
		for i in Globals.tools_compatibility:
			run_shape(i)
		for i in Globals.ALL_TOOL_SHAPES:
			run_shape(i)
		Globals.mcToolLevel = "NETHERITE"
		for i in Globals.chip_pack_amounts:
			Globals.compatibility_chips += i
		if Input.is_action_pressed("plr_shift"):
			for i in Globals.BLUEPRINT_SHAPES:
				run_shape("BLUEPRINT_" + i)
			for i in Globals.get_actions():
				run_shape(i)
			#give_currency("DIAMONDS",100)
	
	if not miningBlocks and not pickaxeCells.is_empty():
		update_pickaxe_blocks()


func get_enemies(in_cells: Array[Vector2i] = []) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for enemy: Node3D in get_parent().get_children().filter(func(e): return e.is_in_group("enemy")):
		if in_cells.has(Vector2i(local_to_map(enemy.position).x,local_to_map(enemy.position).z)): 
			result.append(enemy)
	return result


func update_pickaxe_blocks() -> void:
	miningBlocks = true
	var speed = 0
	var check_for_diamonds = false
	match Globals.mcToolLevel:
		"WOOD":
			speed = 1.15
		"STONE":
			speed = 0.6
		"IRON":
			speed = 0.4
			check_for_diamonds = true
		"DIAMOND":
			speed = 0.3
			check_for_diamonds = true
		"NETHERITE":
			speed = 0.25
			check_for_diamonds = true
		"GOLD":
			speed = 0.2
			Globals.mcToolLevel = "WOOD"
	#speed *= len(cells)
	
	while not pickaxeCells.is_empty():
		var i = pickaxeCells.pick_random()
		$McPickaxe.start(speed)
		await $McPickaxe.timeout
		if check_for_diamonds:
			if randi_range(1,1000) == 1:
				more_currency("DIAMONDS",1)
		Globals.mc_blocks += 1
		set_cell_item(vector_2_to_3(i),0)
		pickaxeCells.erase(i)
	miningBlocks = false


## Returns the heighest cells lower than the player at the coords of [param list]
func heighest_visible_cells(list: Array) -> Array:
	list = list.map(func(e): return vector_2_to_3(e,get_heighest_cell(e,roundi(Globals.player_ref.position.y - 1))))
	return list


## Builds the starting cells
func start_cells():
	var grid := GridMap.new()
	grid.mesh_library = preload("res://Sprites/MeshLibraries/MeshLibrary.tres")
	for x in range(-100,100):
		for z in range(-100,100):
			grid.set_cell_item(Vector3i(x,0,z),randi_range(0,1))
	
	build_cells(grid.get_used_cells(),Vector3.ZERO,true,grid)
	if Globals.is_multiplayer: rpc("build_cells",Vector3.ZERO,true,grid)


## Finds the groups of cells from [param input]
func remove_extras(input: Dictionary) -> Dictionary:
	lastScanned = []
	var map := AStar2D.new()
	for coords in input:
		if input[coords] == 1:
			map.add_point(input.keys().find(coords),coords)
	for coords in input:
		if input[coords] == 1:
			lastScanned.append(coords)
			for i in get_shape(Vector3(coords.x,0,coords.y),{"type":Globals.types.RECT,"x":3,"y":3}):
				if i == coords: continue
				if not input.has(i): continue
				if input[i] == 0: continue
				if map.has_point(input.keys().find(coords)) and map.has_point(input.keys().find(i)):
					map.connect_points(input.keys().find(coords),input.keys().find(i))
	
	lastScanned = Globals.Shape.make_standard(lastScanned)
	
	var groups = {}
	for i in input:
		if input[i] == 0: continue
		var connections = get_all_connections(map,[],input,i)
		var add = true
		for group in groups.values():
			if sorted(group) == sorted(connections):
				add = false
		if add and not connections.is_empty(): groups[Vector2i(connections.map(func(e): return e.x).min(),connections.map(func(e): return e.y).min()) + Vector2i(1,1)] = (Globals.Shape.make_standard(sorted(connections)))
	
	return groups


## Runs [method scan_shape] on each identifiable group in [param groups]. Also handles completion shape and extra patterns for archipelago.
func check_for_shapes(groups: Dictionary, scan := true) -> Array:
	var result := []
	var hasShape := []
	for group in groups.values().duplicate_deep():
		if group.is_empty(): continue
		for shape in Globals.shapes:
			if Globals.shapes[shape].has(group) and groups.values().has(group):
				if scan: scan_shape(groups.find_key(group),shape,group)
				hasShape.append(group)
				result.append(shape)
		if hasShape.has(group): groups.erase(groups.find_key(group))
		if Globals.is_archipelago and scan:
			if not Archipelago.conn.slot_data["completion_shape"].is_empty():
				if Archipelago.conn.slot_data["completion_shape"] in ["0x", "0b"]:
					Archipelago.conn.slot_data["completion_shape"] = ""
				
				if Globals.Shape.all_transformations(Globals.Shape.from_boolean_list(Globals.Shape.binary_or_hex_to_boolean_list(Archipelago.conn.slot_data["completion_shape"]))).has(group): 
					try_finish(true)
			
			for pattern in Globals.all_extra_patterns:
				if pattern.has(group):
					Globals.extra_patterns_found.append(Globals.all_extra_patterns.find(pattern))
					try_finish()
	
	for i in groups.values():
		result.append(i)
		#printerr(i)
		trigger_popup("No data found for pattern '%s'" % Globals.Shape.binary_to_hex(Globals.Shape.shape_to_binary(i)), PopupTypes.NO_DATA)
	return result


## Converts a [Vector2] to a [Vector3]
static func vector_2_to_3(vector, yPos := 0):
	if typeof(vector) == TYPE_VECTOR2:
		return Vector3(vector.x, float(yPos), vector.y)
	else:
		return Vector3i(vector.x, yPos, vector.y)


## Runs [method run_shape] on a shape
func scan_shape(pos: Vector2i, shape: String, group: Array) -> void:
	group = group.map(func(e): return vector_2_to_3(e + pos,0))
	await light_shape(group,0,false)
	run_shape(shape, pos, group)
	await get_tree().create_timer(0.2).timeout
	await light_shape(group,-1,false)


## Highlights the [param cells] on the gridmap
func light_shape(cells: Array, value: int, wait := true) -> void:
	if wait: 
		await get_tree().create_timer(randf_range(0.3,0.9)).timeout
	
	for i in cells:
		$"../ActivationGridMap".set_cell_item(i,value)


#INFO very important
## Gives you a tool or shape or runs an action 
func run_shape(shape: String, center := Vector2i.ZERO, group := [], called_from_ap := false, archipelagoInfo := NetworkItem.new()):
	print(shape)
	
	if Globals.BLUEPRINT_SHAPES.has(shape):
		if not Globals.blueprint_shapes_achieved.has(shape):
			trigger_popup("No Blueprint for: " + shape, PopupTypes.BLUEPRINT)
			return
	
	if Globals.is_archipelago and not Globals.started_archipelago and not called_from_ap:
		Globals.started_archipelago = true
	
	if Globals.Tools.keys().has(shape):
		if Globals.is_archipelago and not called_from_ap:
			send_archipelago_item(Globals.tools_compatibility.keys().find(shape),shape)
		else:
			if not Globals.available_tools.has(Globals.Tools.keys().find(shape) as Globals.Tools):
				Globals.available_tools.append(Globals.Tools.keys().find(shape) as Globals.Tools)
				Globals.tool_shapes[(Globals.Tools.keys().find(shape) as Globals.Tools)] = "NONE"
				var gridPanel = preload("res://Scenes/grid_panel.tscn").instantiate()
				gridPanel.get_child(0).text = shape
				Globals.camera_ref.get_child(0).get_node("SetupTab").get_node("ToolsGrid").add_child(gridPanel)
				
				trigger_popup("New Tool: " + shape + ("" if not Globals.is_archipelago else " From: " + Archipelago.conn.get_player_name(archipelagoInfo.src_player_id)),PopupTypes.TOOL)
	elif Globals.ALL_TOOL_SHAPES.has(shape):
		if Globals.is_archipelago and not called_from_ap:
			send_archipelago_item(Globals.ALL_TOOL_SHAPES.keys().find(shape) + 1000,shape)
		else:
			if not Globals.available_shapes.has(shape):
				Globals.available_shapes.append(shape)
				trigger_popup("New Shape: " + shape + ("" if not Globals.is_archipelago else " From: " + Archipelago.conn.get_player_name(archipelagoInfo.src_player_id)),PopupTypes.SHAPE)
	elif Globals.UPGRADES.has(shape):
		match shape:
			"MC_INVENTORY":
				Globals.mc_inventory_level += 1
	elif Globals.ENEMY_SPAWN_SHAPES.has(shape):
		if not Globals.actions_scanned.has(shape):
			add_action(shape)
			trigger_popup("New Action Triggered: SPAWNED_" + shape,PopupTypes.ACTION)
		
		var pos = map_to_local(local_to_map(Globals.player_ref.position))
		summon_enemy(pos,shape)
		if Globals.is_multiplayer:
			rpc("summon_enemy",pos,shape)
	elif Globals.structure_shapes.keys().has(shape):
		
		match shape:
			"RANDOM_GENERATION":
				build_generation()
			"START":
				start_cells()
			_:
				var cells = Globals.structure_shapes[shape].duplicate()
				var playerPos = map_to_local(Vector3i(center.x,0,center.y))
				var isComplexStructure = Globals.complexStructures.has(shape)
				var structureGrid = null
				
				if isComplexStructure:
					structureGrid = load(Globals.complexStructures[shape]).instantiate()
					
					playerPos += structureGrid.position
					
					for i in structureGrid.get_children():
						structureGrid.remove_child(i)
						i.owner = null
						get_parent().get_node("StructureParent").add_child(i)
						var pos = local_to_map(playerPos)
						pos.y = 0
						pos = map_to_local(pos)
						i.position += pos
				
				build_cells(cells,playerPos,isComplexStructure,shape)
				if Globals.is_multiplayer:
					rpc("build_cells",cells,playerPos,isComplexStructure,shape)
		
		if not Globals.actions_scanned.has(shape):
			add_action(shape)
			trigger_popup("New Action Triggered: BUILT_" + shape,PopupTypes.ACTION)
	elif Globals.COLOR_SHAPES.has(shape):
		set_color(shape)
		if not Globals.actions_scanned.has(shape):
			add_action(shape)
			trigger_popup("New Action Triggered: COLORED_" + shape,PopupTypes.ACTION)
	elif shape.contains("DEFEAT_"):
		if Globals.is_archipelago and not called_from_ap and Globals.ENEMY_SPAWN_SHAPES.has(shape.replace("DEFEAT_","")):
			if Archipelago.conn.slot_data["randomize_enemy_deaths"]: send_archipelago_item(Globals.ENEMY_SPAWN_SHAPES.find(shape.replace("DEFEAT_","")) + 2000,shape)
	elif Globals.SALESMEN.has(shape):
		if not Globals.actions_scanned.has(shape):
			add_action(shape)
		trigger_popup("New Action Triggered: SUMMONED_" + shape,PopupTypes.ACTION)
		for i in Globals.camera_ref.get_node("%Salesmen").get_children():
			if i.summoner == shape:
				i.setup()
				break
	elif shape.contains("BLUEPRINT_") and not shape == "BLUEPRINT_BOOK":
		var blueprint_name = shape.trim_prefix("BLUEPRINT_")
		if not Globals.is_archipelago or called_from_ap:
			Globals.blueprint_shapes_achieved.append(blueprint_name)
			trigger_popup("Blueprint Unlocked: " + blueprint_name, PopupTypes.BLUEPRINT)
		else:
			send_archipelago_item(Globals.BLUEPRINT_SHAPES.find(blueprint_name) + 5001, shape)
	else:
		if not Globals.actions_scanned.has(shape) and not ["RANDOM_ACTION", "RANDOM_ENEMY", "COMPATIBILITY_CHIP", "FLASHBANG_TRAP"].has(shape):
			add_action(shape)
			Globals.new_action.emit(shape)
			trigger_popup("New Action Triggered: " + shape,PopupTypes.ACTION)
		else:
			trigger_popup("Action Triggered: " + shape,PopupTypes.OTHER)
		match shape:
			var x when x.begins_with("SYMBOL_"):
				Globals.letter_scanned.emit()
			var x when x.begins_with("CHIP_PACK_"):
				var pack_index = int(x.trim_prefix("CHIP_PACK_")) - 1
				
				if not Globals.is_archipelago:
					Globals.compatibility_chips += Globals.chip_pack_amounts[pack_index]
					Globals.chip_pack_amounts[pack_index] = 0
				else:
					var chipsBefore := 0
					for i in Globals.CHIPS_IN_PACKS.slice(0, pack_index):
						chipsBefore += i
					
					for i in range(Globals.CHIPS_IN_PACKS[pack_index]):
						send_archipelago_item(i + chipsBefore + 3000, shape + "-" + str(i + 1))
			"COMPATIBILITY_CHIP":
				if Globals.is_archipelago and called_from_ap:
					Globals.compatibility_chips += 1
			"CREEPER":
				for i:SpotLight3D in $"../Biomes".get_children():
					i.light_color = Color(randf_range(0.0,1.0),randf_range(0.0,1.0),randf_range(0.0,1.0))
					i.visible = true
			"RESPAWN":
				Globals.respawn_point = Globals.player_ref.position
				Globals.bed_pattern = []
			"W":
				Globals.player_ref.velocity.y += 20
				send_knockbacklink_from_action(Vector3(0, 20, 0), "%s scanned a W", "W")
			"L":
				Globals.player_ref.velocity.y -= 20
				send_knockbacklink_from_action(Vector3(0, -20, 0), "%s scanned an L", "L")
			"BIG_W":
				Globals.player_ref.velocity.y += 40
				send_knockbacklink_from_action(Vector3(0, 40, 0), "%s scanned a big W", "BIG_W")
			"BIG_L":
				Globals.player_ref.velocity.y -= 40
				send_knockbacklink_from_action(Vector3(0, 40, 0), "%s scanned a big L", "BIG_L")
			"ZIG":
				send_knockbacklink_from_action(Globals.player_ref.velocity * 9, "Zig! - %s", "ZIG")
				Globals.player_ref.velocity *= 10
			"ZAG":
				send_knockbacklink_from_action(Globals.player_ref.velocity * 19, "Zag! - %s", "ZAG")
				Globals.player_ref.velocity *= 20
			"ZOG":
				send_knockbacklink_from_action(Globals.player_ref.velocity * 39, "Zog! - %s", "ZOG")
				Globals.player_ref.velocity *= 40
			"COMPASS":
				var cells = get_shape(Vector3i(local_to_map(Globals.player_ref.position).x,0,local_to_map(Globals.player_ref.position).z),"BASE_RECT")
				
				var chosenCell = cells[0]
				for i:Vector2i in cells:
					if vector_min(i,chosenCell) == i:
						chosenCell = i
				
				for i in cells:
					set_cell_item(vector_2_to_3(i),1)
				
				set_cell_item(Vector3i(chosenCell.x,0,chosenCell.y),0)
				
				Globals.camera_ref.get_node("HUD/MarginContainer/HBoxContainer/CompassLabel").visible = true
			"SENDER":
				Globals.player_ref.savedVelocity = - ((Globals.player_ref.position - (Globals.respawn_point)).normalized() * 20)
				send_knockbacklink_from_action(Globals.player_ref.savedVelocity, "%s has been sent", "SENDER")
			"UNSENDER":
				Globals.player_ref.savedVelocity = ((Globals.player_ref.position - (Globals.respawn_point)).normalized() * 20)
				send_knockbacklink_from_action(Globals.player_ref.savedVelocity, "%s has been unsent", "UNSENDER")
			"GROUNDER":
				Globals.player_ref.velocity = Vector3.ZERO
			"STONE":
				if Globals.mcToolLevel == "WOOD":
					Globals.mcToolLevel = "STONE"
			"IRON":
				if Globals.mcToolLevel == "STONE":
					Globals.mcToolLevel = "IRON"
			"GOLD":
				if Globals.mcToolLevel == "IRON":
					Globals.mcToolLevel = "GOLD"
			"DIAMOND":
				if Globals.mcToolLevel == "GOLD" or Globals.mcToolLevel == "IRON":
					Globals.mcToolLevel = "DIAMOND"
				new_currency("DIAMONDS",8.0)
			"NETHERITE":
				if Globals.mcToolLevel == "DIAMOND":
					Globals.mcToolLevel = "NETHERITE"
			"SMALL_SPEED":
				multiply_attribute("speed",["+",2],10)
			"NO":
				Globals.player_ref.position.y = -1
			"THUMB":
				if randi_range(0,1) == 0:
					multiply_attribute("speed",["/",3],4)
				else:
					multiply_attribute("speed",["*",3],4)
			"DOT":
				if not Globals.player_ref.get_node("CeilRay").is_colliding(): Globals.player_ref.position.y += 1
			"L_HA":
				multiply_attribute("speed",["/",4],6)
			"CHAIR":
				Globals.player_ref.sitting = not Globals.player_ref.sitting
			"CROWN":
				hit_enemy(3,"16_SQR")
			"6_PACK":
				Globals.player_ref.strength += 0.5
			"SUMMON_BIRDS":
				for i in get_parent().get_children().filter(func(e): return e.is_in_group("enemy")):
					i.position.y = 1
			"WALKING_PERSON":
				Globals.player_ref.strength += 0.25
				multiply_attribute("speed",["*",1.5],8)
			"TEA":
				Globals.player_ref.strength += 5
			"FLOAT":
				multiply_attribute("gravity",["/",4],10)
			"BOUNCE":
				Globals.player_ref.velocity *= -1
				send_knockbacklink_from_action(Globals.player_ref.velocity * 2, "%s has bounced", "BOUNCE")
			"UNDERSIDE":
				Globals.player_ref.position.y *= -1
				multiply_attribute("gravity",["*",-1],12)
			"MULTIGRAVITY":
				multiply_attribute("gravity",["*",2],9)
			"SCALE_UP":
				multiply_attribute("scale",["*",2],12)
			"SCALE_DOWN":
				multiply_attribute("scale",["/",2],12)
			"MED_SPEED":
				multiply_attribute("speed",["+",5],10)
			"RANDOM_ACTION":
				while true:
					var action = Globals.shapes.keys().pick_random()
					if not (Globals.Tools.keys().has(shape) or Globals.ALL_TOOL_SHAPES.has(shape)):
						run_shape(action,Vector2i.ZERO,[],true)
						break
			"RANDOM_ENEMY":
				var pos = map_to_local(local_to_map(Globals.player_ref.position))
				for i in range(randi_range(0,10)):
					var enemyShape = Globals.ENEMY_SPAWN_SHAPES.pick_random()
					summon_enemy(pos,enemyShape)
					if Globals.is_multiplayer:
						rpc("summon_enemy",pos,enemyShape)
			"CURRENCY_CUBICS":
				new_currency("CUBICS",1)
			"CURRENCY_AGNI": 
				new_currency("AGNI",20)
			"BLOCK":
				Globals.mc_blocks += 64
			"MAZE":
				make_maze(20,Vector3i(center.x,0,center.y))
			"STRENGTHEN_BOUNDS":
				Globals.bounds_velocity += 20
				await get_tree().create_timer(90).timeout
				Globals.bounds_velocity -= 20
			"BED":
				Globals.player_ref.sitting = not Globals.player_ref.sitting
				Globals.respawn_point = Globals.player_ref.position
				Globals.bed_pattern = group.map(func(e): return Vector2i(e.x,e.z-4) + center)
			"FREE_CHIPS":
				Globals.free_compatibility_chips()
			"BLUEPRINT_BOOK":
				if Globals.is_archipelago and not called_from_ap:
					send_archipelago_item(5000, "BLUEPRINT_BOOK")
				else:
					Globals.blueprints_active = true
			"FLASHBANG_TRAP":
				if not flash_banging:
					flash_banging = true
					var oldColor = Globals.current_color
					set_color("TOOL_COLOR", Globals.Tools.PLATFORM, true)
					await get_tree().create_timer(20).timeout
					set_color(oldColor)
					flash_banging = false
			"WEAKEN_BOUNDS":
				Globals.bounds_velocity -= 20
				await get_tree().create_timer(90).timeout
				Globals.bounds_velocity += 20
			"TREMOR":
				Globals.player_ref.strength -= 20
				multiply_attribute("speed",["/",20],10)
				multiply_attribute("gravity",["*",20],10)
				if not flash_banging:
					flash_banging = true
					var oldColor = Globals.current_color
					set_color("TOOL_COLOR", Globals.Tools.PLATFORM, true)
					await get_tree().create_timer(20).timeout
					set_color(oldColor)
					flash_banging = false
			"WHALE":
				play_sound("whale")
			"ARROW":
				var standard = []
				for i in group:
					standard.append(Vector2i(i.x,i.z))
				standard = Globals.Shape.make_standard(standard)
				var amount = [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1)][Globals.shapes["ARROW"].find(standard)]
				amount *= 30
				Globals.player_ref.velocity += amount
				send_knockbacklink_from_action(amount, "%s was shot like an arrow", "ARROW")
	
	Globals.update_blueprints.emit()


## Logs an action
func add_action(shape:String) -> void:
	Globals.actions_scanned.append(shape)
	try_finish()
	var panel = preload("res://Scenes/grid_panel.tscn").instantiate()
	panel.selectable = false
	panel.get_child(0).text = shape
	panel.custom_minimum_size = Vector2(155,60)
	Globals.camera_ref.get_child(0).get_node("ActionsTab").get_child(0).get_child(0).add_child(panel)


## Spawns an enemy at position [param pos], enemy kind is specified with [param shape]
@rpc("any_peer","call_remote")
func summon_enemy(pos:Vector3,shape:String):
	var enemy = load("res://Scenes/"+shape+".tscn").instantiate()
	enemy.position = pos
	await get_tree().create_timer(2).timeout
	get_parent().add_child(enemy)


## Places all of the [param cells]
@rpc("any_peer","call_remote")
func build_cells(cells:Array,onPosition:Vector3,isComplexStructure:=false,structureGrid=null,matchGround:=false) -> void:
	if typeof(structureGrid) == TYPE_STRING and isComplexStructure: structureGrid = load(Globals.complexStructures[structureGrid]).instantiate()
	var structureSize = len(cells)
	
	var repeatAmount = ceil(structureSize / 100.0) if structureSize < 5000 else 200
	
	while not cells.is_empty():
		for i in range(repeatAmount):
			if cells.is_empty(): continue
			var currentCell = cells.pick_random()
			var actualCell = local_to_map(Vector3(onPosition.x,0,onPosition.z)) + currentCell
			cells.erase(currentCell)
			if isComplexStructure:
				set_cell_item(actualCell,structureGrid.get_cell_item(currentCell))
			elif matchGround:
				set_cell_item(actualCell,get_cell_item(Vector3i(actualCell.x,0,actualCell.z)))
			else:
				set_cell_item(actualCell,1)
		
		if structureSize < 5000: await get_tree().create_timer(0.001 / structureSize).timeout
		else: await get_tree().process_frame

## Makes a maze with [param width] 
func make_maze(width: int, center: Vector3i) -> void:
	var current_cell = Vector2i.ZERO
	var tried_cells = null
	var past_cells = []
	while len(past_cells) < ((width + 1) ** 2) and tried_cells != []:
		if not past_cells.has(current_cell):
			for neighbor in get_neighboring_cells(Vector3i(current_cell.x, 0, current_cell.y)):
				if not past_cells.has(Vector2i(neighbor.x, neighbor.z)):
					set_cell_item(neighbor + center, 0)
			set_cell_item(Vector3i(current_cell.x, 0, current_cell.y) + center, 1)
			if not past_cells.is_empty():
				var middle_cell = (current_cell + past_cells[-1]) / 2
				set_cell_item(Vector3i(middle_cell.x, 0, middle_cell.y) + center, 1)
			
			await get_tree().process_frame
		
		past_cells.erase(current_cell)
		past_cells.append(current_cell)
		var nextCells = [current_cell + Vector2i(2,0), current_cell + Vector2i(-2,0), current_cell + Vector2i(0,2), current_cell + Vector2i(0,-2)].filter(func(e): return not (past_cells.has(e) or (abs(e.x) > width) or (abs(e.y) > width)))
		if nextCells.is_empty():
			if tried_cells == null: tried_cells = past_cells.duplicate_deep()
			tried_cells.erase(current_cell)
			if not tried_cells.is_empty(): current_cell = tried_cells.pick_random()
		else:
			current_cell = nextCells.pick_random()
			tried_cells = null


## Gives you a popup with [param text] and colored by the [param type] (can be overriden with [param override_color])
func trigger_popup(text: String, type: PopupTypes, override_color := Color.TRANSPARENT) -> void:
	var amountSame = 1
	for i in Globals.camera_ref.get_child(0).get_node("PopupBox").get_children():
		var panelText = i.get_child(0).text
		
		if panelText.is_empty():
			continue
		elif panelText.ends_with("x)"): 
			panelText = panelText.left(panelText.rfind("(") - 1)
			if panelText == text:
				amountSame += int(i.get_child(0).text.replace(panelText,"").left(-2).right(-2))
				i.queue_free()
				i.get_child(0).text = ""
		elif panelText == text:
			amountSame += 1
			i.queue_free()
			i.get_child(0).text = ""
	if amountSame > 1: text += " (" + str(amountSame) + "x)"
	
	var label = Label.new()
	label.label_settings = LabelSettings.new()
	label.label_settings.font_size = 30
	label.label_settings.font = preload("res://Sprites/font_bigger.png")
	label.text = text
	var panel = PanelContainer.new()
	panel.modulate = POPUP_COLORS[type]
	if override_color != Color.TRANSPARENT:
		panel.modulate = override_color
	panel.add_child(label)
	panel.name = text
	panel.z_index = 200
	Globals.camera_ref.get_child(0).get_node("PopupBox").add_child(panel)
	
	Globals.allPopups.append(text)
	
	print_rich("[color=" + panel.modulate.to_html(false) + "]" + text + "[/color]")
	
	await get_tree().process_frame
	if is_instance_valid(label):
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = clamp(label.size.x, 0, 1000)
	
	await get_tree().create_timer(POPUP_TIME).timeout
	if is_instance_valid(panel):
		label.label_settings.font_size = 15
		label.custom_minimum_size.x = clamp(label.size.x, 0, 400)
		panel.z_index = 0
		Globals.camera_ref.get_child(0).get_node("PopupBox").remove_child(panel)
		Globals.camera_ref.get_child(0).get_node("DebugTab/ScrollContainer/VBoxContainer").add_child(panel)
		#panel.queue_free()


## Something
static func get_all_connections(map: AStar2D, not_include: Array, input: Dictionary, coords: Vector2i) -> Array:
	var checked = []
	
	if input[coords] == 1:
		if not (not_include + checked).has(coords):
			checked.append(coords)
			for i in map.get_point_connections(input.keys().find(coords)):
				if not (not_include + checked).has(input.keys()[i]):
					var i_result = get_all_connections(map, not_include + checked, input, input.keys()[i])
					checked.append_array(i_result)
	return checked


## Sets the color scheme of the gridmap from [param color_name]
func set_color(color_name: String, overriden_tool := Globals.current_tool, called_from_ap := false) -> void:
	Globals.current_color = color_name
	if not Globals.found_colors.has(color_name) and not called_from_ap:
		Globals.found_colors.append(color_name)
	var color_list: Array = Globals.COLOR_SHAPES[color_name]
	if color_name == "TOOL_COLOR": 
		color_list = [Globals.get_tool_color(Globals.Tools.find_key(overriden_tool)), Color.WHITE, Color.WHITE, Color.WHITE]
	for mesh_index: int in Array(mesh_library.get_item_list()):
		mesh_library.get_item_mesh(mesh_index).material.albedo_color = color_list[mesh_index]


## Gets all the cells from [param shape]'s data
static func get_shape(center:Vector3i,shape) -> Array:
	if typeof(shape) == TYPE_STRING:
		shape = Globals.ALL_TOOL_SHAPES[shape]
	if shape.is_empty(): return []
	
	var result = []
	match shape.type:
		Globals.types.RECT:
			result = full_points_for_rect(shape,center)
		Globals.types.SQUIRCLE:
			result = full_points_for_rect(shape,center)
			#result.erase(Vector2i(top_left_point(center,Vector2i(shape.x,shape.y))))
			#var ceiling = Vector2i(ceili((shape.x - 1)/2),ceili((shape.y - 1)/2))
			#result.erase(Vector2i(center.x + ceiling.x, center.z - ceiling.y))
			#result.erase(Vector2i(center.x + ceiling.x, center.z + ceiling.y))
			#result.erase(Vector2i(center.x - ceiling.x, center.z + ceiling.y))
			var mins = Vector2i(result.map(func(e): return e.x).min(), result.map(func(e): return e.y).min())
			var maxes = Vector2i(result.map(func(e): return e.x).max(), result.map(func(e): return e.y).max())
			
			result.erase(Vector2i(mins.x,mins.y))
			result.erase(Vector2i(maxes.x,mins.y))
			result.erase(Vector2i(maxes.x,maxes.y))
			result.erase(Vector2i(mins.x,maxes.y))
		Globals.types.PLUS:
			for x in range(-floor(shape.x/2.0),ceil(shape.x/2.0)):
				for y in range(-shape.w + 1, shape.w):
					if not result.has(Vector2i(x + center.x, y + center.z)):
						result.append(Vector2i(x + center.x, y + center.z))
			for y in range(-floor(shape.y/2.0),ceil(shape.y/2.0)):
				for x in range(-shape.w + 1, shape.w):
					if not result.has(Vector2i(x + center.x, y + center.z)):
						result.append(Vector2i(x + center.x, y + center.z))
		Globals.types.DIAGONAL:
			var tl = top_left_point(center,Vector2i(shape.len,shape.len))
			for x in range(shape.len):
				for y in range(shape.len):
					if abs(y - x) < shape.w:
						result.append(Vector2i(x,y))
			
			if not shape.tl:
				var typedResult: Array[Vector2i]
				typedResult.assign(result)
				result = preload("res://Scripts/globals.gd").Shape.rotate_points(typedResult)
			
			result = result.map(func(e): return e + tl)
			
			#for dist in range(shape.len):
				#result.append(Vector2i(center.x + ((dist - floor(shape.len/2.0))) * (1 if shape.tl else -1),center.z + (dist - floor(shape.len/2.0))))
		Globals.types.LINE:
			for row in range(-floor(shape.w/2.0),ceil(shape.w/2.0)):
				for dist in range(-floor(shape.len/2.0),ceil(shape.len/2.0)):
					result.append(Vector2i(center.x + (row if shape.vertical else dist), center.z + (dist if shape.vertical else row)))
		Globals.types.TRIANGLE:
			for x in range(-floor(shape.x/2.0),ceil(shape.x/2.0)):
				for y in range(-floor(shape.y/2.0),ceil(shape.y/2.0)):
					if shape.y * x > shape.x * y: continue
					if not result.has(Vector2i(x + center.x,y + center.z)):
						result.append(Vector2i(x + center.x,y + center.z))
		Globals.types.LOOP:
			result = full_points_for_rect(shape,center)
			for i in rect_points(shape.x-2,shape.y-2,Vector2(center.x-(floor(shape.x/2))+shape.w,center.z-(floor(shape.y/2))+shape.w)): result.erase(i)
		Globals.types.CIRCLE:
			result = rect_points(shape.d+1,shape.d+1,top_left_point(center,Vector2i(shape.d,shape.d)))
			for i in (result.duplicate_deep()):
				if abs((((i.x - center.x + floor(shape.d/2.0)) - floor(shape.d/2)) ** 2) + (((i.y - center.z - floor(shape.d/2.0)) + floor(shape.d/2)) ** 2)) > floor(shape.d/2) ** 2:
					result.erase(i)
		Globals.types.DIAMOND:
			result = rect_points(shape.len,shape.len,top_left_point(center,Vector2i(shape.len,shape.len)))
			result = result.filter(func(e): return abs(e.x-center.x)+abs(e.y-center.z) <= (shape.len/2 - 1))
		Globals.types.X:
			var all = []
			for i in [true,false]:
				all.append_array(get_shape(center,{"type":Globals.types.DIAGONAL,"len":shape.len,"tl":i,"w":shape.w}))
			for i in all:
				if not result.has(i):
					result.append(i)
		Globals.types.SEMICIRCLE:
			result = get_shape(center,{"type":Globals.types.CIRCLE,"d":shape.d})
			var logic: Callable
			match shape.dir:
				"n":
					logic = func(e): return e.y <= center.z
				"s":
					logic = func(e): return e.y >= center.z
				"e":
					logic = func(e): return e.x >= center.x
				"w":
					logic = func(e): return e.x <= center.x
			result = result.filter(logic)
		Globals.types.QUADRANT:
			result = get_shape(center,{"type":Globals.types.CIRCLE,"d":shape.d})
			var logic: Callable
			match shape.dir:
				"ne":
					logic = func(e): return e.y <= center.z and e.x >= center.x
				"se":
					logic = func(e): return e.y >= center.z and e.x >= center.x
				"nw":
					logic = func(e): return e.y <= center.z and e.x <= center.x
				"sw":
					logic = func(e): return e.y >= center.z and e.x <= center.x
			result = result.filter(logic)
		Globals.types.OCTAGON:
			var diamondShape = get_shape(center,{"type":Globals.types.DIAMOND,"len":(2 * (shape.w - shape.x))})
			var squareShape = get_shape(center,{"type":Globals.types.RECT,"x":shape.w,"y":shape.w})
			for i in squareShape:
				if diamondShape.has(i):
					result.append(i)
		Globals.types.ISOSCELES:
			var triangle = get_shape(center - Vector3i(0,0,ceili(shape.x/2.0)),{"type":Globals.types.TRIANGLE,"x":shape.x/2,"y":shape.y})
			var triangles = triangle + triangle.map(func(e): return ((e - Vector2i(center.x,center.z)) * Vector2i(-1,1)) + Vector2i(center.x,center.z) - Vector2i(ceili(shape.x/2.0),0))
			for i in triangles:
				var positioned = i
				positioned.y += shape.y / 2
				positioned.x += ceili(shape.x/4.0)
				if not result.has(positioned):
					result.append(positioned)
		Globals.types.ASTERISK:
			var x = get_shape(center,{"type":Globals.types.X,"len":shape.len,"w":shape.w})
			var plus = get_shape(center,{"type":Globals.types.PLUS,"x":shape.len,"y":shape.len,"w":shape.w})
			for i in x + plus:
				if not result.has(i):
					result.append(i)
		Globals.types.RING:
			var inside = get_shape(center,{"type":Globals.types.CIRCLE,"d":shape.i})
			for i in get_shape(center,{"type":Globals.types.CIRCLE,"d":shape.o}):
				if not inside.has(i):
					result.append(i)
		Globals.types.TRAPEZIOD:
			var rect = get_shape(center,{"type":Globals.types.RECT,"x":shape.t,"y":shape.h})
			var t1 = get_shape(center + Vector3i((shape.t + shape.b)/4,0,0),{"type":Globals.types.TRIANGLE,"x":(shape.b-shape.t)/2,"y":shape.h})
			var t2 = t1.map(func(e): return Vector2i((2 * center.x) - e.x - 1,e.y))
			for i in rect + t1 + t2:
				if not result.has(i):
					result.append(i)
		Globals.types.HEXAGON:
			var trap = get_shape(center - Vector3i(0,0,shape.h/4 - 1),{"type":Globals.types.TRAPEZIOD,"b":shape.b,"t":shape.t,"h":shape.h/2})
			for i in trap + trap.map(func(e): return Vector2i(e.x, (2 * center.z) - e.y)):
				if not result.has(i):
					result.append(i)
	return result


## Gets [method rect_points] with regular dimensions
static func full_points_for_rect(shape:Dictionary,center:Vector3i) -> Array:
	return rect_points(shape.x,shape.y,top_left_point(center,Vector2i(shape.x,shape.y)))


## Gets the top left point with the given [param dimensions] and the [param center]
static func top_left_point(center:Vector3i,dimensions:Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(center.x-(floor(dimensions.x/2)),center.z-(floor(dimensions.y/2)))


## Returns rectangle points
static func rect_points(x:int,y:int,tl:Vector2i) -> Array[Vector2i]:
	var result:Array[Vector2i] = []
	for xRan in range(0,x):
		for yRan in range(0,y):
			result.append(Vector2i(xRan,yRan) + tl)
	return result


## Returns the [param array] sorted
static func sorted(array:Array) -> Array:
	array.sort()
	return array


## Returns the minimum vector
static func vector_min(vect1:Vector2i,vect2:Vector2i) -> Vector2i:
	if abs(vect1.x) + abs(vect1.y) < abs(vect2.x) + abs(vect2.y):
		return vect1
	else:
		return vect2


## Hits enemies in the shape [param shape]
func hit_enemy(dist:float,shape:String = Globals.tool_shapes[Globals.current_tool]) -> void:
	var cells = get_shape(Vector3i(local_to_map(Globals.player_ref.position).x,0,local_to_map(Globals.player_ref.position).z),shape)
	cells = cells.map(func(e): return Vector3i(e.x,2,e.y))
	for enemy:Node3D in get_parent().get_children().filter(func(e): return e.is_in_group("enemy")):
		if cells.has(local_to_map(enemy.position)): 
			enemy.savedVelocity = ((enemy.position - (Globals.respawn_point)).normalized() * 20 * (dist + Globals.player_ref.strength))


## Gets the surrounding cells of [param coords]
func get_neighboring_cells(coords:Vector3i) -> Array:
	var result = []
	
	for x in range(coords.x - 1,coords.x + 2):
		#for y in range(coords.y - 1,coords.y + 2):
		for z in range(coords.z - 1,coords.z + 2):
			#if get_cell_item(Vector3i(x,y,z)) != -1:
			result.append(Vector3i(x,coords.y,z))
	
	return result


## Finds the mode of the [param array]
static func mode(array: Array) -> Variant:
	var result := {}
	for i in array:
		if result.has(i):
			result[i] += 1
		else:
			result[i] = 1
	return result.find_key(result.values().max())


## Builds the random generation
func build_generation() -> void:
	if not generatingTerrain:
		generatingTerrain = true
		#terrainThread.start(height_generation.bind(get_shape(Vector3i.ZERO,"200_SQR")))
		#var cells = await terrainThread.wait_to_finish()
		var cells = await height_generation(get_shape(Vector3i.ZERO,"200_SQR"))
		build_cells(cells, Vector3.ZERO, false, null, true)
		if Globals.is_multiplayer:
			rpc("build_cells", cells, Vector3.ZERO, false, null, true)
		generatingTerrain = false


## Randomly generates terrain
func height_generation(shapeCells:Array, wait := true) -> Array:
	var cells = []
	var cellsToYVals = {}
	
	for i in shapeCells:
		cells.append(vector_2_to_3(i))
		cellsToYVals[i] = 0
	
	var grid = GridMap.new()
	grid.mesh_library = load("res://Sprites/MeshLibraries/MeshLibrary.tres")
	grid.cell_size = Vector3(1,1,1)
	
	var leftCells = cellsToYVals.keys().duplicate(true)
	
	var nextCell = null
	const ogHeightMap = [-1,0,0,0,0,0,1,1,1,1,1,1]
	var heightMap = [-1,0,0,0,0,0,1,1,1,1,1,1]
	
	while not leftCells.is_empty():
		var currentCell
		if nextCell == null:
			currentCell = leftCells.pick_random()
			heightMap = ogHeightMap.duplicate(true)
		else:
			currentCell = nextCell
		
		var surroundingYVals = []
		for x in range(currentCell.x - 1,currentCell.x + 2):
			for y in range(currentCell.y - 1,currentCell.y + 2):
				if Vector2i(x,y) != currentCell:
					if cellsToYVals.has(Vector2i(x,y)):
						var value = cellsToYVals[Vector2i(x,y)]
						if value != 0:
							surroundingYVals.append(value)
					else:
						var value = get_heighest_cell(Vector2i(x,y))
						if value != 0: surroundingYVals.append(value)
		
		@warning_ignore("integer_division")
		var yVal = 0
		if not surroundingYVals.is_empty():
			yVal = surroundingYVals.reduce(func(a,n): return a + n) / len(surroundingYVals)
			yVal += heightMap.pick_random()
			if surroundingYVals.count(mode(surroundingYVals)) > 5:
				yVal = mode(surroundingYVals)
		else:
			yVal += heightMap.pick_random()
		yVal = clamp(yVal,1,Globals.MAX_HEIGHT)
		
		cellsToYVals[currentCell] = yVal
		
		leftCells.erase(currentCell)
		
		if randi_range(0,(40 - abs(len(ogHeightMap) - len(heightMap)))) == 0:
			heightMap = ogHeightMap.duplicate(true)
		else:
			if randi_range(0,1) == 0:
				if randi_range(0,25) == 0:
					heightMap.erase(heightMap.pick_random())
			else:
				for i in range(randi_range(1,3)):
					match randi_range(-1,15):
						-1:
							heightMap.append(0)
						0:
							heightMap.append(0)
						1:
							heightMap.append(0)
						2:
							heightMap.append(2)
						3:
							heightMap.append(2)
		
		nextCell = pick_next_cell(currentCell,leftCells)
		
		if len(leftCells) % 20 == 0 and wait:
			await get_tree().process_frame
	
	leftCells = cellsToYVals.keys().duplicate(true)
	while not leftCells.is_empty():
		var currentCell = leftCells.pick_random()
		
		var surroundingYVals = []
		for x in range(currentCell.x - 1,currentCell.x + 2):
			for y in range(currentCell.y - 1,currentCell.y + 2):
				if Vector2i(x,y) != currentCell:
					if cellsToYVals.has(Vector2i(x,y)):
						var value = cellsToYVals[Vector2i(x,y)]
						if value != 0:
							surroundingYVals.append(value)
		
		var yVal = cellsToYVals[currentCell]
		if not surroundingYVals.is_empty():
			if surroundingYVals.count(mode(surroundingYVals)) > 4:
				yVal = mode(surroundingYVals)
			elif len(surroundingYVals.filter(func(e): return e > yVal)) > 6:
				yVal += 1
		yVal = clamp(yVal,1,Globals.MAX_HEIGHT)
		
		cellsToYVals[currentCell] = yVal
		
		leftCells.erase(currentCell)
		
		if len(leftCells) % 10 == 0 and wait:
			await get_tree().process_frame
	
	for i in cellsToYVals:
		cells.erase(vector_2_to_3(i))
		cells.append(Vector3i(i.x,cellsToYVals[i],i.y))
	
	for i in cells.duplicate(true):
		var surroundingYVals = []
		for x in range(i.x - 1, i.x + 2):
			for y in range(i.z - 1, i.z + 2):
				if cellsToYVals.has(Vector2i(x,y)):
					surroundingYVals.append(cellsToYVals[Vector2i(x,y)])
				else:
					var value = get_heighest_cell(Vector2i(x,y))
					if value != 0: surroundingYVals.append(value)
		
		for y in range(surroundingYVals.min(), i.y - 1):
			cells.append(Vector3i(i.x,clamp(y + 1,1,Globals.MAX_HEIGHT),i.z))
	
	return add_structures(cells)


## Chooses a new cell for terrain generation
func pick_next_cell(currentCell:Vector2i,leftCells:Array) -> Variant:
	var result = null
	var distance = 1
	
	while result == null:
		var possibleNextCells = []
		for x in range(currentCell.x - distance,currentCell.x + distance + 1):
			for y in range(currentCell.y - distance,currentCell.y + distance + 1):
				possibleNextCells.append(Vector2i(x,y))
		possibleNextCells = possibleNextCells.filter(func(e): return leftCells.has(e))
		if not possibleNextCells.is_empty():
			result = possibleNextCells.pick_random()
		elif randi_range(0,53) == 0:
			return null
		distance += 1
	
	return result


## Does nothing
func add_structures(cells:Array) -> Array:
	return cells
	#var structureOrigins = []
	#@warning_ignore("static_called_on_instance")
	#var structures = {"FOUNTAIN":Globals.load_voxels("res://Scenes/StructureMaps/tut_map.tscn")}
	#for i in range(randi_range(2,30)):
		#var origin = cells.pick_random()
		#if structureOrigins.filter(func(e:Vector3i): return e.distance_to(origin) < 20).is_empty():
			#structureOrigins.append(origin)
			#
			#cells += structures.values().pick_random()
	#
	#return cells


## Gets the heighest cell at the [param pos]
func get_heighest_cell(pos:Vector2i,MAX_HEIGHT:int=Globals.MAX_HEIGHT) -> int:
	var result = 0
	var currentIndex = MAX_HEIGHT
	while result == 0 and currentIndex > 0:
		if get_cell_item(Vector3i(pos.x,currentIndex,pos.y)) != -1:
			result = currentIndex
		else:
			currentIndex -= 1
	
	return result


## Sends the gridmap's data to peers
@rpc("any_peer","call_remote")
func send_map() -> void:
	var result = {}
	for i in get_used_cells():
		result[i] = get_cell_item(i)
	rpc_id(multiplayer.get_remote_sender_id(),"reset_map",result)


## Resets the gridmap
@rpc("authority","call_remote")
func reset_map(mapInfo:Dictionary) -> void:
	clear()
	for i in mapInfo:
		set_cell_item(i,mapInfo[i])


## Multiplies the [param attribute]
func multiply_attribute(attribute:String,value:Array,time:float) -> void:
	Globals.player_ref.multipliers[attribute].changes.append(value)
	Globals.player_ref.updateMultipliers()
	await get_tree().create_timer(time).timeout
	Globals.player_ref.multipliers[attribute].changes.erase(value)
	Globals.player_ref.updateMultipliers()


## Gives you a new currency of [param type]
func new_currency(type:String,amount:float) -> void:
	if not Globals.currencies.has(type): give_currency(type,amount)


## Increases the amount of currency of [param type] if you already have discovered it
func more_currency(type:String,amount:float) -> void:
	if Globals.currencies.has(type): give_currency(type,amount)


## Increases the amount of currency of [param type]
func give_currency(type:String,amount:float) -> void:
	if Globals.currencies.has(type):
		Globals.currencies[type] += amount
	else:
		Globals.currencies[type] = amount
	
	if Globals.camera_ref.get_child(0).get_node("MoneyTab").get_node("CurrencyContainer").get_children().filter(func(e): return e.get_child(0).text == "CURRENCY_" + type).is_empty():
		
		var panel = preload("res://Scenes/grid_panel.tscn").instantiate()
		panel.selectable = false
		panel.get_child(0).text = "CURRENCY_" + type
		panel.custom_minimum_size = Vector2(140,60)
		
		Globals.camera_ref.get_child(0).get_node("MoneyTab").get_node("CurrencyContainer").add_child(panel)


## Sends the notification that you found the location to the ap server
func send_archipelago_item(id:int,shape:String) -> void:
	if not Globals.archipelagoLocationsFound.has(shape):
		#print("Outgoing location: ", id)
		Archipelago.collect_location(id)
		Archipelago.conn.scout(id,0,archipelago_popup)


## Sends an archipelago item by the [param id]
func send_item_by_id(id: int) -> void:
	send_archipelago_item(id, get_archipelago_location_name(id))


## Gets the name of the archipelago location at the [param id]
func get_archipelago_location_name(id: int) -> String:
	if id >= 5000:
		if id == 5000:
			return "BLUEPRINT_BOOK"
		return "BLUEPRINT_" + Globals.BLUEPRINT_SHAPES[id - 5001]
	elif id >= 4000:
		return Globals.ALL_SHOP_ITEMS[id - 4000]
	elif id >= 3000:
		var pack: int
		var index_in_pack = id - 3000 + 1
		for i in range(len(Globals.CHIPS_IN_PACKS)):
			if index_in_pack <= Globals.CHIPS_IN_PACKS[i]:
				pack = i + 1
			else:
				index_in_pack -= Globals.CHIPS_IN_PACKS[i]
		return "CHIP_PACK_" + str(pack) + "-" + str(index_in_pack)
	elif id >= 2000:
		return ["RED_PILL","TRI_ENEMY","ZOOM_ENEMY","SMALL_BIRD"][id - 2000]
	elif id >= 1000:
		return Globals.ALL_TOOL_SHAPES.keys()[id - 1000]
	elif id >= 0:
		return Globals.tools_compatibility.keys()[id]
	return ""


## Gives you a popup when you receive an item from Archipelago
func archipelago_popup(info: NetworkItem) -> void:
	var playerName = Archipelago.conn.get_player_name(info.dest_player_id)
	var itemName = info.get_name()
	trigger_popup("Archipelago Item: " + playerName + "'s " + itemName, PopupTypes.ARCHIPELAGO_SEND)


## Checks if you can finish Archipelago
func try_finish(fromFinishShape:=false) -> void:
	if Globals.is_archipelago: 
		if len(Globals.actions_scanned) >= int(Archipelago.conn.slot_data["actions_needed"]):
			if not Globals.scanned_all_actions and int(Archipelago.conn.slot_data["actions_needed"]) > 0:
				trigger_popup("Scanned All Actions", PopupTypes.ARCHIPELAGO_GOAL)
				Globals.scanned_all_actions = true
			@warning_ignore("static_called_on_instance")
			if Globals.array_has_all(Globals.extra_patterns_found,range(len(Archipelago.conn.slot_data["needed_patterns"]))): 
				if not Globals.scanned_all_extra_patterns and len(Archipelago.conn.slot_data["needed_patterns"]) > 0:
					trigger_popup("Scanned All Needed Patterns", PopupTypes.ARCHIPELAGO_GOAL)
					Globals.scanned_all_extra_patterns = true
				if (Archipelago.conn.slot_data["completion_shape"].is_empty() or fromFinishShape):
					finish_archipelago() #TODO maybe add amount of extra shapes needed?


## Sends the Archipelago goal signal
func finish_archipelago() -> void:
	Archipelago.set_client_status(AP.ClientStatus.CLIENT_GOAL)
	
	if not Globals.finished_archipelago:
		trigger_popup("Finished Archipelago", PopupTypes.ARCHIPELAGO_GOAL)
		Globals.finished_archipelago = true


## Makes a sound player
func make_sound_player(bus: StringName = &"Master", temporary := false) -> AudioStreamPlayer:
	var channel: AudioStreamPlayer = AudioStreamPlayer.new()
	channel.autoplay = true
	channel.bus = bus
	if temporary: 
		channel.finished.connect(channel.queue_free)
	Globals.player_ref.add_child(channel)
	return channel


## Plays a sound player
func play_sound(sound_name: String, vol: float = 1.0) -> void:
	var player: AudioStreamPlayer = make_sound_player(&"Master", true)
	await player.tree_entered
	player.stream = load("res://Sounds/" + sound_name + ".mp3")
	player.volume_linear = vol
	player.play()


## Sends a knockbacklink when called from an action
func send_knockbacklink_from_action(knockback: Vector3, cause := "%s triggered the wrong action", action := "NONE"):
	if Globals.is_archipelago:
		@warning_ignore("static_called_on_instance")
		if Globals.array_has_any(Globals.knockbacklink_sources, ["Any", "Actions", action]):
			Globals.send_knockbacklink(knockback, cause)


func _on_bulb_timer_timeout() -> void:
	for cell in bulbCells.duplicate(true):
		set_cell_item(cell,bulbCells[cell])
		bulbCells.erase(cell)
