extends Node3D
## Earth (Module A). Root of scenes/earth.tscn.
## Slowly rotates the shader sphere; keeps the shader's sun_direction
## pointed at the scene's first DirectionalLight3D if one is present,
## otherwise leaves the shader default. No autoload dependencies:
## loads standalone in a /tmp copy test scene.

@export var rotation_speed: float = 0.01  # radians per second
@export var sun_direction: Vector3 = Vector3(0.35, 0.45, -0.82)

@onready var _mesh: MeshInstance3D = $EarthMesh


func _ready() -> void:
	_update_sun_direction()


func _process(delta: float) -> void:
	if _mesh != null:
		_mesh.rotate_y(rotation_speed * delta)


func _update_sun_direction() -> void:
	if _mesh == null:
		return
	var mat := _mesh.get_surface_override_material(0) as ShaderMaterial
	if mat == null:
		var mesh := _mesh.mesh as SphereMesh
		if mesh != null:
			mat = mesh.material as ShaderMaterial
	if mat == null:
		return
	var dir := sun_direction.normalized()
	# Prefer a real scene light over the exported default.
	var parent := get_parent()
	if parent != null:
		for node in parent.get_children():
			if node is DirectionalLight3D:
				# Light shines along -basis.z; sun is opposite that.
				dir = (-(node as DirectionalLight3D).global_transform.basis.z).normalized()
				break
	mat.set_shader_parameter("sun_direction", dir)
