shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.22, 0.23, 0.24);
uniform vec3 line_color : source_color = vec3(0.36, 0.38, 0.41);
uniform float cell_size = 1.0;
uniform float line_width = 0.015;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = abs(fract(world_pos.xz / cell_size - 0.5) - 0.5) * cell_size;
	float d = min(cell.x, cell.y);
	float line = 1.0 - smoothstep(line_width * 0.5, line_width, d);
	ALBEDO = mix(base_color, line_color, line);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
