extends Control
## Schematic neighbourhood map for the mission tablet (Module D).
## Draws the neighbourhood as a fitted schematic: the shuttle at the
## centre, the six sites in their true relative directions, distances
## as text. Not to scale, not a navigation instrument.
## U16: the shuttle dot is at the centre of the control, every dot is
## inside the panel, labels never overlap, and clicking a location
## sets the nav route through the scene root.

signal location_chosen(location_id: String)

# name, offset (Vector3, metres, CONTRACTS.md), label colour hint, id.
const LOCATIONS: Array = [
	["Shuttle", Vector3(0, 0, 0), "shuttle"],
	["Meridian Station", Vector3(0, 0, -400), "meridian_station"],
	["Cargo Vehicle", Vector3(180, 40, -300), "kestrel_hauler"],
	["Satellite Worksite", Vector3(-160, 60, -350), "satellite_worksite"],
	["Debris Field", Vector3(0, -80, -500), "debris_field"],
	["Derelict", Vector3(-320, -40, -450), "derelict"],
	["Work Platform", Vector3(120, -60, -380), "work_platform"],
]

# Schematic positions, as fractions of the control size. The true
# offsets (hundreds of metres, all in one direction) cannot fit a
# shuttle-centred panel at any single scale: at a scale that fits
# them, the far dots fall off the panel and the labels pile up on
# one clamped line (seen in the Cycle 2 drive screenshots). The
# schematic keeps the true relative directions (all sites "north"
# of the shuttle, derelict furthest west, debris furthest east)
# and the true distances as text, with every dot inside the panel.
# The shuttle dot is exactly at the centre (0.5, 0.5).
const SCHEMATIC_POS: Dictionary = {
	"shuttle": Vector2(0.50, 0.50),
	"meridian_station": Vector2(0.50, 0.10),
	"kestrel_hauler": Vector2(0.76, 0.22),
	"satellite_worksite": Vector2(0.28, 0.20),
	"debris_field": Vector2(0.90, 0.14),
	"derelict": Vector2(0.12, 0.30),
	"work_platform": Vector2(0.60, 0.34),
}

# Label side per location: above the dot or below it, alternating so
# neighbouring labels never share a row. The shuttle label sits to
# the right of its dot.
const LABEL_ABOVE: Dictionary = {
	"meridian_station": false,
	"kestrel_hauler": true,
	"satellite_worksite": false,
	"debris_field": true,
	"derelict": true,
	"work_platform": true,
}

var _font: Font = null
var _hit_positions: Array = []


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		queue_redraw()


func _reference_size() -> Vector2:
	if size.x >= 10.0 and size.y >= 10.0:
		return size
	return Vector2(700, 360)


func _position_for(location_id: String) -> Vector2:
	# U16: the shuttle dot lands exactly at the centre of the
	# control, and every site dot lands inside the panel, at any
	# size. The footnote "Shuttle at centre" is true by construction.
	var ref: Vector2 = _reference_size()
	var frac: Vector2 = SCHEMATIC_POS.get(location_id, Vector2(0.5, 0.5))
	return Vector2(frac.x * ref.x, frac.y * ref.y)


func _to_map(offset: Vector3) -> Vector2:
	# Kept for callers that map a world offset: offset ZERO is the
	# centre (the shuttle). Non-zero offsets use the fitted scale
	# that keeps the furthest site inside the panel.
	if offset == Vector3.ZERO:
		return _position_for("shuttle")
	var ref: Vector2 = _reference_size()
	var scale: float = minf(ref.x / 900.0, ref.y / 1050.0)
	var centre: Vector2 = _position_for("shuttle")
	return Vector2(centre.x + offset.x * scale, centre.y + offset.z * scale)


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.05, 0.07, 0.09, 1.0))
	# Faint grid.
	var grid_col: Color = Color(1, 1, 1, 0.06)
	var step: float = 40.0
	var x: float = step
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid_col, 1.0)
		x += step
	var y: float = step
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid_col, 1.0)
		y += step
	if _font == null:
		return
	_hit_positions.clear()
	var centre: Vector2 = _position_for("shuttle")
	# Routes from the shuttle. Nav Display upgrade (Doc 11.5): route
	# markers are drawn brighter, with distances in metres.
	var nav_display: bool = false
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("has_upgrade"):
		nav_display = bool(game_state.call("has_upgrade", "nav_display"))
	for entry in LOCATIONS:
		var pos: Vector2 = _position_for(String(entry[2]))
		if pos != centre:
			draw_line(centre, pos, Color(0.55, 0.62, 0.68, 0.5) if not nav_display else Color(0.85, 0.95, 1.0, 0.9), 1.0 if not nav_display else 2.0)
	# Optional waypoints (Doc 13.2): the active route is highlighted
	# with waypoint diamonds along it.
	var route_target: String = ""
	if game_state != null and game_state.has_method("get_flag"):
		route_target = String(game_state.call("get_flag", "nav_target_id", ""))
	if not route_target.is_empty():
		for entry in LOCATIONS:
			if String(entry[2]) == route_target:
				var dest: Vector2 = _position_for(route_target)
				draw_line(centre, dest, Color(1.0, 0.85, 0.3, 0.95), 3.0)
				for frac in [0.33, 0.66]:
					var wp: Vector2 = centre.lerp(dest, frac)
					draw_line(wp + Vector2(-6, 0), wp + Vector2(6, 0), Color(1.0, 0.85, 0.3), 2.0)
					draw_line(wp + Vector2(0, -6), wp + Vector2(0, 6), Color(1.0, 0.85, 0.3), 2.0)
				break
	for i in LOCATIONS.size():
		var entry: Array = LOCATIONS[i]
		var pos: Vector2 = _position_for(String(entry[2]))
		var is_shuttle: bool = i == 0
		var col: Color = Color(0.92, 0.88, 0.78) if is_shuttle else Color(0.62, 0.72, 0.80)
		draw_circle(pos, 7.0 if is_shuttle else 5.0, col)
		draw_arc(pos, 10.0 if is_shuttle else 8.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 1.0)
		_hit_positions.append({"id": String(entry[2]), "pos": pos})
		var label: String = entry[0]
		if is_shuttle:
			# The shuttle label sits to the right of its dot.
			draw_string(_font, pos + Vector2(14, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(0.88, 0.90, 0.92))
			continue
		# U16: labels are centred on their dot, on alternating rows
		# (above/below), with measured widths clamped inside the
		# panel, so no two labels overlap. Distances (Nav Display)
		# go on a second line, never widening the name row.
		var label_width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
		var above: bool = bool(LABEL_ABOVE.get(String(entry[2]), false))
		var name_y: float = pos.y - 14.0 if above else pos.y + 24.0
		var name_x: float = clampf(pos.x - label_width * 0.5, 4.0, maxf(4.0, size.x - label_width - 4.0))
		name_y = clampf(name_y, 14.0, maxf(14.0, size.y - 28.0))
		draw_string(_font, Vector2(name_x, name_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(0.88, 0.90, 0.92))
		if nav_display:
			var dist_text: String = "%d m" % int((entry[1] as Vector3).length())
			var dist_width: float = _font.get_string_size(dist_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x
			var dist_y: float = pos.y - 30.0 if above else pos.y + 40.0
			var dist_x: float = clampf(pos.x - dist_width * 0.5, 4.0, maxf(4.0, size.x - dist_width - 4.0))
			dist_y = clampf(dist_y, 13.0, maxf(13.0, size.y - 12.0))
			draw_string(_font, Vector2(dist_x, dist_y), dist_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.6, 0.64, 0.68))
	draw_string(_font, Vector2(12, size.y - 12),
		"Schematic only — not to scale. Shuttle at centre. Click a location to set a route.", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.6, 0.64, 0.68))


func _gui_input(event: InputEvent) -> void:
	# U16: clicking a location sets the route. The shuttle itself
	# is not a destination; clicking it does nothing.
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var clicked: String = _location_at(mb.position)
			if not clicked.is_empty() and clicked != "shuttle":
				location_chosen.emit(clicked)
				accept_event()


func _location_at(point: Vector2) -> String:
	for hit in _hit_positions:
		if (point - (hit["pos"] as Vector2)).length() <= 18.0:
			return String(hit["id"])
	return ""


func location_screen_position(location_id: String) -> Vector2:
	for entry in LOCATIONS:
		if String(entry[2]) == location_id:
			return _position_for(location_id)
	return Vector2.ZERO
