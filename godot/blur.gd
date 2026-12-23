class_name MotionBlur
extends CompositorEffect
## Bewegungsunschärfe aus Tiefe und Kamerabewegung, das eigene Auto bleibt scharf. Nur im Forward+-Renderer.

const CODE := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src; layout(set = 0, binding = 1) uniform sampler2D dep; layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform P { vec4 r0, r1, r2, c0, c1, c2, tn, k; } p; // Sicht -> alte Sicht, Sicht -> Auto, Öffnungen, (nah, fern, Stärke + 10 bei Schutzring, Turbo)
vec3 view(vec2 uv, float d){ float z = p.k.x * p.k.y / (p.k.x + d * (p.k.y - p.k.x)); return vec3((uv.x * 2. - 1.) * p.tn.x, (1. - uv.y * 2.) * p.tn.y, -1.) * z; }
bool own(vec3 v){ vec4 q = vec4(v, 1.); if (p.k.z > 9. && abs(dot(p.c1, q)) < .3 && length(vec2(dot(p.c0, q) / 1.80, dot(p.c2, q) / 3.13)) < 1.) return true; vec3 c = abs(vec3(dot(p.c0, q), dot(p.c1, q) - .62, dot(p.c2, q))); return c.x < 1.12 && c.y < .62 && c.z < 2.52; }
void main(){ ivec2 s = textureSize(src, 0), i = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(i, s))) return; vec2 uv = (vec2(i) + .5) / vec2(s); vec4 c = texelFetch(src, i, 0);
  if (p.k.z < 0.) { imageStore(dst, i, c); return; }
  vec3 v = view(uv, texelFetch(dep, i, 0).r); if (!own(v)) { vec4 q = vec4(v, 1.); vec3 o = vec3(dot(p.r0, q), dot(p.r1, q), dot(p.r2, q)); vec2 u = o.z < -.05 ? vec2(o.x / (-o.z * p.tn.z), -o.y / (-o.z * p.tn.w)) * .5 + .5 : uv; vec2 m = (uv - u) * mod(p.k.z, 10.), r = uv - .5; m += (uv - vec2(.5, .56)) * dot(r, r) * .11 * p.k.w; float l = length(m); m *= min(1., .045 / max(l, 1e-5));
    if (l > .0007) { float w = 1., n = fract(52.9829189 * fract(dot(vec2(i), vec2(.06711056, .00583715)))); vec3 a = c.rgb; for (int j = 1; j <= 8; j++) { vec2 t = clamp(uv - m * ((float(j) - n) / 8. - .35), vec2(0.), vec2(1.)); if (!own(view(t, textureLod(dep, t, 0.).r))) { a += textureLod(src, t, 0.).rgb; w += 1.; } } c.rgb = a / w; } }
  imageStore(dst, i, c); }
"""

var strength := 0.5
var boost := 0.0
var ring := false
var car := Transform3D()
var prev := Transform3D()
var prev_tan := Vector2.ONE
var reset := true
var _rd: RenderingDevice
var _sh: RID
var _pipe: RID
var _smp: RID
var _tmp: RID
var _size := Vector2i.ZERO


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	RenderingServer.call_on_render_thread(_setup)


func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if not _rd:
		return
	var s := RDShaderSource.new()
	s.source_compute = CODE
	var sp := _rd.shader_compile_spirv_from_source(s)
	if sp.compile_error_compute:
		push_error(sp.compile_error_compute)
		return
	_sh = _rd.shader_create_from_spirv(sp)
	_pipe = _rd.compute_pipeline_create(_sh)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_smp = _rd.sampler_create(st)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for r: RID in [_tmp, _smp, _sh]:
			if r.is_valid():
				_rd.free_rid(r)


func _tex(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = b
	u.add_id(_smp)
	u.add_id(t)
	return u


func _img(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = b
	u.add_id(t)
	return u


func _rows(t: Transform3D) -> Array:
	var b := t.basis
	return [b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z]


func _render_callback(_type: int, data: RenderData) -> void:
	if not _pipe.is_valid():
		return
	var bufs: RenderSceneBuffersRD = data.get_render_scene_buffers()
	var sd := data.get_render_scene_data()
	var size := bufs.get_internal_size()
	if size.x < 8:
		return
	var cam := sd.get_cam_transform()
	var pr := sd.get_cam_projection()
	var tn := Vector2(1.0 / absf(pr.x.x), 1.0 / absf(pr.y.y))
	if reset:
		prev = cam
		prev_tan = tn
		reset = false
	if size != _size:
		if _tmp.is_valid():
			_rd.free_rid(_tmp)
		var f := RDTextureFormat.new()
		f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		f.width = size.x
		f.height = size.y
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		_tmp = _rd.texture_create(f, RDTextureView.new())
		_size = size
	var pc := PackedFloat32Array(_rows(prev.affine_inverse() * cam) + _rows(car.affine_inverse() * cam) + [tn.x, tn.y, prev_tan.x, prev_tan.y, 0.25, 9000.0, strength + (10.0 if ring else 0.0), boost]).to_byte_array()
	var color := bufs.get_color_layer(0)
	var depth := bufs.get_depth_layer(0)
	for pass_ in 2:
		if pass_ == 1:
			pc.encode_float(120, -1.0)
		var us := UniformSetCacheRD.get_cache(_sh, 0, [_tex(0, color if pass_ == 0 else _tmp), _tex(1, depth), _img(2, _tmp if pass_ == 0 else color)])
		var l := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(l, _pipe)
		_rd.compute_list_bind_uniform_set(l, us, 0)
		_rd.compute_list_set_push_constant(l, pc, pc.size())
		_rd.compute_list_dispatch(l, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
		_rd.compute_list_end()
	prev = cam
	prev_tan = tn
