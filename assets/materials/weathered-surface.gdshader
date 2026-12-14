shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The imported props use small color palettes with nearest sampling and clamped UVs.
uniform sampler2D palette_texture : source_color, filter_nearest, repeat_disable, hint_default_white;
uniform sampler2D wear_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float tiling = 1.0;
uniform float weather_amount = 1.0;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.8;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float bump_strength = 0.12;
uniform vec2 source_uv_scale = vec2(1.0);
uniform vec2 source_uv_offset = vec2(0.0);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 weights = pow(abs(normalize(world_normal)), vec3(5.0));
	weights /= max(dot(weights, vec3(1.0)), 0.001);
	vec3 at = world_position * tiling;
	vec3 weather = texture(wear_map, at.zy).rgb * weights.x
		+ texture(wear_map, at.xz).rgb * weights.y
		+ texture(wear_map, at.xy).rgb * weights.z;
	vec3 color = texture(palette_texture, UV * source_uv_scale + source_uv_offset).rgb * tint.rgb;
	if (use_vertex_color) {
		color *= COLOR.rgb;
	}
	float brightness = dot(color, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(color, vec3(brightness), weather_amount * 0.075)
		* mix(1.0, weather.r, weather_amount);
	ROUGHNESS = mix(base_roughness, weather.g, weather_amount * 0.58);
	METALLIC = base_metallic;

	// Derivatives of world-projected height allow the same fine relief on box and UV-atlas meshes.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 tangent_x = cross(dy, NORMAL);
	vec3 tangent_y = cross(NORMAL, dx);
	float area = dot(dx, tangent_x);
	float height = weather.b * bump_strength / tiling;
	vec3 gradient = sign(area) * (dFdx(height) * tangent_x + dFdy(height) * tangent_y);
	NORMAL = normalize(max(abs(area), 0.000001) * NORMAL - gradient);
}
