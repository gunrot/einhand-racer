extends SubViewport
## Backt die Berge am Horizont in eine Textur. Der Raymarcher (Shaders.MOUNTAIN_SHADER) läuft nur, wenn sich seine
## Farben ändern (Tageszeit, Wetter); im Spiel zeigt die Fläche danach nur noch die fertige Textur.
## Die Kamera bewegt sich im Laufband-Modell kaum, und die Berge stehen 760 m bis 9 km weit weg: das gebackene Bild
## sieht deshalb aus wie das live gerechnete.

const WATCHED := ["night", "haze_c", "sky_light", "rain", "live"]   # Werte, die Sky3D zur Laufzeit setzt

var material: ShaderMaterial   # Material des Raymarchers; Sky3D findet es über den Knoten "Mountains"
var _key := ""


## Baut den Back-Viewport auf: Fläche mit dem Raymarcher an derselben Stelle wie die sichtbare Fläche.
func setup(mat: ShaderMaterial, mesh: Mesh, xform: Transform3D, size_px: Vector2i, eye: Vector3) -> void:
	material = mat
	name = "MountainBake"
	size = size_px
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	mat.set_shader_parameter("bake", true)
	mat.set_shader_parameter("bake_eye", eye)
	var q := MeshInstance3D.new()
	q.name = "Mountains"
	q.mesh = mesh
	q.material_override = mat
	q.transform = xform
	q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	var cam := Camera3D.new()
	cam.far = 20000.0
	add_child(cam)
	cam.position = eye
	cam.look_at_from_position(eye, xform.origin, Vector3.UP)
	cam.current = true


func _key_now() -> String:
	var parts := PackedStringArray()
	for p in WATCHED:
		var v = material.get_shader_parameter(p)
		if v is Vector3:
			parts.append("%.3f,%.3f,%.3f" % [v.x, v.y, v.z])
		elif v is float or v is int:
			parts.append("%.3f" % float(v))
		else:
			parts.append(str(v))
	return ";".join(parts)


## Neu backen, sobald sich eine Farbe der Berge geändert hat (auch beim ersten Bild).
func _process(_delta: float) -> void:
	var k := _key_now()
	if k != _key:
		_key = k
		render_target_update_mode = SubViewport.UPDATE_ONCE
