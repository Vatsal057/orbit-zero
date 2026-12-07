extends RefCounted
## Module B: input-action registry (CONTRACTS.md).
## Call InputSetup.ensure_actions() once before play (the player controller
## also calls it in _ready, so instancing player.tscn is enough). Idempotent:
## running it twice never duplicates an event.
## Binding decisions (owned by Module B, per CONTRACTS.md):
##   E = roll_right. Interact is T + middle mouse, NEVER E.
##   Space = move_up AND push-off (Space while braced / near a wall).
##   Mouse wheel adjusts thrust, it does NOT roll.
##   P = photo only; pause is Esc only (CONTRACTS lists P for both pause and
##   photo; P cannot do both, so pause keeps Esc and photo keeps P).
## The final table is also written to res://data/controls.json.

const DEADZONE := 0.2


static func ensure_actions() -> void:
    var bindings: Dictionary = _bindings()
    for action in bindings:
        if not InputMap.has_action(action):
            InputMap.add_action(action, DEADZONE)
        else:
            InputMap.action_set_deadzone(action, DEADZONE)
        var events: Array = bindings[action]
        for event in events:
            if not InputMap.action_has_event(action, event):
                InputMap.action_add_event(action, event)


static func rebind_action(action: String, keycode: Key) -> void:
    # Replace the FIRST keyboard event for one action IN PLACE,
    # keeping mouse events and any other keyboard events (U20:
    # move_down keeps its Ctrl binding when C is rebound), and
    # keeping the event order stable so repeated rebinds always
    # replace the same primary slot instead of rotating through
    # the secondary keys. If the action has no keyboard event yet,
    # the new key is appended. A later duplicate of the new key
    # is dropped so one key never appears twice.
    if not InputMap.has_action(action):
        InputMap.add_action(action, DEADZONE)
    var events: Array = InputMap.action_get_events(action)
    var fresh: InputEventKey = _key(keycode)
    var replaced: bool = false
    var rebuilt: Array = []
    for event in events:
        if event is InputEventKey:
            var code: Key = (event as InputEventKey).physical_keycode
            if code == KEY_NONE:
                code = (event as InputEventKey).keycode
            if not replaced:
                rebuilt.append(fresh)
                replaced = true
            elif code == keycode:
                continue
            else:
                rebuilt.append(event)
        else:
            rebuilt.append(event)
    if not replaced:
        rebuilt.append(fresh)
    for event in events:
        InputMap.action_erase_event(action, event)
    for event in rebuilt:
        InputMap.action_add_event(action, event)


static func get_bound_keys(action: String) -> Array:
    # ALL keyboard keys bound to an action, in InputMap order (U20:
    # move_down reports both C and Ctrl). Mouse events are excluded;
    # callers that need them read the InputMap directly.
    var keys: Array = []
    if not InputMap.has_action(action):
        return keys
    for event in InputMap.action_get_events(action):
        if event is InputEventKey:
            var code: Key = (event as InputEventKey).physical_keycode
            if code == KEY_NONE:
                code = (event as InputEventKey).keycode
            if code != KEY_NONE and not keys.has(code):
                keys.append(code)
    return keys


static func action_using_key(keycode: Key, except_action: String = "") -> String:
    # The first other action already bound to this key, or "" (U20
    # conflict check). Esc is reserved as the cancel key and is never
    # reported as a usable conflict.
    if keycode == KEY_NONE or keycode == KEY_ESCAPE:
        return ""
    for action in InputMap.get_actions():
        if String(action) == except_action:
            continue
        for event in InputMap.action_get_events(String(action)):
            if event is InputEventKey:
                var code: Key = (event as InputEventKey).physical_keycode
                if code == KEY_NONE:
                    code = (event as InputEventKey).keycode
                if code == keycode:
                    return String(action)
    return ""


static func apply_custom_bindings(bindings: Dictionary) -> void:
    for action in bindings:
        var keycode: int = int(bindings[action])
        if keycode > 0:
            rebind_action(String(action), keycode as Key)


static func get_bound_key(action: String) -> Key:
    if not InputMap.has_action(action):
        return KEY_NONE
    for event in InputMap.action_get_events(action):
        if event is InputEventKey:
            return (event as InputEventKey).physical_keycode
    return KEY_NONE


static func _bindings() -> Dictionary:
    return {
        "move_forward": [_key(KEY_W)],
        "move_back": [_key(KEY_S)],
        "move_left": [_key(KEY_A)],
        "move_right": [_key(KEY_D)],
        "move_up": [_key(KEY_SPACE)],
        "move_down": [_key(KEY_C), _key(KEY_CTRL)],
        "roll_left": [_key(KEY_Q)],
        "roll_right": [_key(KEY_E)],
        "brake": [_key(KEY_SHIFT)],
        "grab": [_key(KEY_F), _mouse(MOUSE_BUTTON_LEFT)],
        "throw": [_key(KEY_G), _mouse(MOUSE_BUTTON_RIGHT)],
        "secure": [_key(KEY_R)],
        "interact": [_key(KEY_T), _mouse(MOUSE_BUTTON_MIDDLE)],
        "use_tablet": [_key(KEY_TAB)],
        "pause": [_key(KEY_ESCAPE)],
        "photo": [_key(KEY_P)],
        "toggle_flashlight": [_key(KEY_L)],
        "eva_tether": [_key(KEY_V)],
        "toggle_auto_brake": [_key(KEY_B)],
        "push_object": [_key(KEY_H)],
        "pull_object": [_key(KEY_J)],
        "held_rotate_up": [_key(KEY_UP)],
        "held_rotate_down": [_key(KEY_DOWN)],
        "held_rotate_left": [_key(KEY_LEFT)],
        "held_rotate_right": [_key(KEY_RIGHT)],
        "cycle_camera": [_key(KEY_X)],
    }


static func _key(keycode: Key) -> InputEventKey:
    var event := InputEventKey.new()
    event.physical_keycode = keycode
    return event


static func _mouse(button: MouseButton) -> InputEventMouseButton:
    var event := InputEventMouseButton.new()
    event.button_index = button
    return event
