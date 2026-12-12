extends GutTest
const PlayerCar := preload("res://player_car.gd")
const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")

func test_protection_blink_does_not_interrupt_headlights_or_other_effects() -> void:
	Cfg._ensure()
	var previous_sky := Gfx.sky3d
	Gfx.sky3d = true
	var host := Node3D.new()
	add_child_autofree(host)
	var rig := PlayerCar.new()
	rig.build(host)
	Gfx.sky3d = previous_sky
	var head := rig.node.get_node("Headlight") as SpotLight3D
	head.visible = true
	rig.flames[0].visible = true
	rig.show_effects(false, 0.15, false)
	assert_true(rig.node.visible)
	assert_true(head.is_visible_in_tree(), "the road light must stay on during an invisible blink phase")
	assert_true(rig.flames[0].visible)
	assert_gt(rig._body_visuals.size(), 0)
	for part in rig._body_visuals: assert_false(part.visible)
	rig.show_effects(false, 0.0, false)
	for part in rig._body_visuals: assert_true(part.visible)
	rig.node.hide()
	rig.show_effects(false, 0.0, false)
	assert_false(rig.node.visible, "game-over hiding still controls the entire car")

func test_player_effects_match_the_palette_and_keep_particle_budget_small() -> void:
	Cfg._ensure()
	var flame := PlayerCar.make_flame()
	autofree(flame)
	assert_lte(flame.amount, 8)
	assert_lte(flame.lifetime, 0.25)
	assert_eq(flame.color_ramp.get_color(0), Color(0.98, 0.70, 0.34, 0.55))
	assert_true(flame.mesh is QuadMesh)
	assert_not_null(flame.mesh.material.albedo_texture)
	assert_eq(flame.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var rig := PlayerCar.new()
	var shield := rig._make_shield()
	autofree(shield)
	var material: ShaderMaterial = shield.material_override
	assert_lte(float(material.get_shader_parameter("opacity")), 0.2)
	var tint: Color = material.get_shader_parameter("rim_tint")
	assert_gt(tint.g, tint.b)
