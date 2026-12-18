shader_type sky;

uniform vec3 sun;
uniform vec3 moon;
uniform float dusk;
uniform float drift;
uniform bool early;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float haze(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void sky() {
	vec3 ray = EYEDIR;
	float elevation = max(0.0, ray.y);
	float blue_hour = smoothstep(0.08, 0.92, dusk);
	float daylight = 1.0 - smoothstep(0.25, 0.68, dusk);
	float sunset = max(0.0, dot(ray, sun));
	float sun_angle = length(ray - sun);
	float moon_angle = length(ray - moon);
	vec3 rim = mix(vec3(0.75, 0.72, 0.65), vec3(1.0, 0.59, 0.29), sunset * sunset);
	rim = mix(rim, vec3(0.19, 0.25, 0.33), blue_hour);
	vec3 zenith = mix(vec3(0.17, 0.34, 0.46), vec3(0.023, 0.046, 0.098), blue_hour);
	if (early) {
		zenith = vec3(0.15, 0.35, 0.47);
		rim = mix(vec3(0.94, 0.73, 0.52), vec3(1.0, 0.84, 0.66), sunset);
	}
	vec3 air = mix(zenith, rim, exp(-3.15 * elevation));
	air += daylight * vec3(0.55, 0.34, 0.12) * exp(-4.3 * sun_angle);
	air += blue_hour * vec3(0.17, 0.23, 0.30) * exp(-6.0 * moon_angle);
	if (!AT_CUBEMAP_PASS) {
		float disc = 1.0 - smoothstep(0.013, 0.016, sun_angle);
		air += daylight * vec3(1.0, 0.85, 0.57) * (1.7 * disc + 0.88 * exp(-25.0 * sun_angle));
		air += blue_hour * vec3(0.62, 0.70, 0.76) * (1.0 - smoothstep(0.010, 0.013, moon_angle));
		vec2 p = ray.xz / (0.18 + elevation);
		vec2 high = p * vec2(1.7, 5.3) + vec2(drift, 0.0);
		float veil = haze(high) * 0.68 + haze(high * 2.3) * 0.32;
		vec2 low = p * vec2(1.35, 2.5) + vec2(2.4 * drift, 7.2);
		float bank = haze(low) * 0.58 + haze(low * 2.1) * 0.27 + haze(low * 5.3) * 0.15;
		float mass = smoothstep(early ? 0.55 : 0.43, 0.77, bank + (veil - 0.5) * 0.12);
		float above = smoothstep(0.01, 0.20, elevation);
		vec3 shade = mix(vec3(0.42, 0.42, 0.46), vec3(0.064, 0.092, 0.14), blue_hour);
		vec3 silver = mix(vec3(1.0, 0.76, 0.50), vec3(0.24, 0.31, 0.38), blue_hour);
		vec3 cloud = mix(shade, silver, (1.0 - mass) * (0.38 + 0.62 * sunset));
		air = mix(air, silver, above * smoothstep(0.46, 0.85, veil) * 0.28);
		air = mix(air, cloud, above * mass * 0.76);
	}
	COLOR = air;
}
