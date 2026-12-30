shader_type spatial;
// Windows you can look into. The room behind the glass is not modelled: it is worked out per pixel,
// so thousands of rooms cost almost nothing. UV.x = 0 home, 1 office, 2 shop, 3 lobby.
uniform float night = 0.0;
uniform vec3 tower_col[3] : source_color;

varying vec3 lp;
varying flat vec3 lc;
varying flat vec4 cust;
varying flat float kind;

float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	cust = INSTANCE_CUSTOM;
	kind = floor(UV.x + 0.5);
	lp = VERTEX;
	lc = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

vec3 box_hit(vec3 p, vec3 d, vec3 lo, vec3 hi, out vec3 n) {
	vec3 t = (mix(lo, hi, step(vec3(0.0), d)) - p) / (d + vec3(equal(d, vec3(0.0))) * 1e-5);
	float m = min(t.x, min(t.y, t.z));
	n = -sign(d) * vec3(equal(vec3(m), t));
	return p + d * m;
}

void fragment() {
	vec3 d = normalize(lp - lc);
	float seed = cust.z;
	vec3 n;
	vec3 col;
	float lit;          // is the light on in this room
	vec3 lamp = vec3(1.0, 0.80, 0.55);
	float day_in = 0.15;
	vec3 tint = vec3(0.02);
	float metal = 0.0;
	if (kind < 0.5) {                                  // a room at home
		float H = 3.1;
		vec3 hit = box_hit(lp, d, vec3(-1.6, 0.0, -3.6), vec3(1.6, H, 0.06), n);
		float r = h1(seed * 13.0 + 1.0);
		vec3 wall = r < 0.3 ? vec3(0.78, 0.70, 0.58) : r < 0.5 ? vec3(0.55, 0.63, 0.66) : r < 0.7 ? vec3(0.80, 0.77, 0.72) : r < 0.85 ? vec3(0.62, 0.66, 0.52) : vec3(0.74, 0.55, 0.45);
		col = wall;
		if (n.y > 0.5) col = vec3(0.34, 0.21, 0.12) * (0.8 + 0.3 * step(0.06, fract(hit.x * 5.0)));
		if (n.y < -0.5) col = vec3(0.82, 0.80, 0.76);
		if (n.z > 0.5) {                               // back wall: a picture, a door and a sofa
			vec2 q = hit.xy;
			vec2 pc = vec2(mix(-0.9, 0.5, h1(seed * 7.0)), 1.75);
			vec2 a = abs(q - pc);
			if (a.x < 0.38 && a.y < 0.28) col = a.x < 0.33 && a.y < 0.23 ? mix(vec3(0.2, 0.35, 0.5), vec3(0.75, 0.45, 0.2), h1(seed * 31.0 + floor(q.x * 5.0))) : vec3(0.10, 0.07, 0.05);
			if (abs(q.x - 1.15) < 0.42 && q.y < 2.1) col = vec3(0.42, 0.28, 0.17);
		}
		float tz = (-2.2 - lp.z) / d.z;                // furniture stands in the middle of the room
		vec3 s = lp + d * tz;
		if (abs(s.x + 0.35) < 0.95 && s.y < 0.82 && s.y < 0.45 + 0.37 * step(abs(s.x + 0.35), 0.80) && s.z > hit.z) { col = mix(vec3(0.35, 0.16, 0.13), vec3(0.16, 0.25, 0.33), step(0.5, h1(seed * 5.0))); hit = s; }
		lit = step(h1(seed * 3.0 + 0.3), 0.46);
		vec3 bulb = vec3(0.0, 2.6, -1.8);
		float fall = 1.0 / (0.6 + 0.55 * dot(hit - bulb, hit - bulb));
		col *= day_in * (1.0 - night) * exp(hit.z * 0.42) * 0.9 + lit * night * fall * 2.6 * lamp;
		// Curtains or a blind, just behind the glass
		vec3 c = lp + d * ((-0.10 - lp.z) / d.z);
		float cr = h1(seed * 17.0 + 2.0);
		float width = cr < 0.62 ? mix(0.16, 0.46, h1(seed * 23.0)) : 0.0;
		float drop = cr >= 0.62 && cr < 0.86 ? mix(0.3, 1.4, h1(seed * 29.0)) : 0.0;
		float edge = 0.70 - abs(c.x);
		float ff = 0.5 + 0.5 * sin(c.x * 46.0 + sin(c.y * 2.0));
		vec3 cloth = mix(vec3(0.84, 0.81, 0.74), mix(vec3(0.55, 0.20, 0.17), vec3(0.28, 0.38, 0.48), h1(seed * 41.0)), step(0.6, h1(seed * 37.0)));
		float light = 0.26 * (1.0 - night) + lit * night * 0.75;
		if (edge < width) col = cloth * mix(0.55, 1.0, ff) * light * mix(vec3(1.0), lamp * 1.2, night);
		else if (c.y > 2.62 - drop && drop > 0.0) col = vec3(0.80, 0.77, 0.69) * (0.86 + 0.14 * step(0.2, fract(c.y * 14.0))) * light * mix(vec3(1.0), lamp * 1.2, night);
	} else if (kind < 1.5) {                           // an office floor of a glass tower
		vec3 hit = box_hit(lp, d, vec3(-1.6, 0.0, -6.0), vec3(1.6, 3.1, 0.06), n);
		float X = lp.x + cust.x;
		col = vec3(0.62, 0.64, 0.66);
		if (n.y > 0.5) col = vec3(0.20, 0.22, 0.26);
		lit = step(h1(floor(cust.y / 3.2 + 0.5) * 7.7 + floor(cust.x / 9.6) * 3.1 + floor(cust.w) + seed * 0.01), 0.42);
		float tubes = 0.0;
		if (n.y < -0.5) { col = vec3(0.70); vec2 g = abs(fract(vec2(hit.x / 1.6 + 0.5, hit.z / 1.8)) - 0.5); tubes = step(g.x, 0.32) * step(g.y, 0.09); }
		if (n.z > 0.5) { if (hit.y < 1.1 && fract(hit.x * 0.62) < 0.75) col = vec3(0.26, 0.23, 0.20); if (abs(hit.x) < 0.5 && hit.y > 1.2 && hit.y < 2.0) col = vec3(0.10, 0.22, 0.34); }
		vec3 cool = vec3(0.95, 0.97, 1.0);
		col *= day_in * (1.0 - night) * exp(hit.z * 0.26) * 0.6 + lit * (0.02 + 0.50 * night) * cool * exp(hit.z * 0.05);
		col += tubes * lit * cool * (0.22 + 1.2 * night);
		vec3 bl = lp + d * ((-0.12 - lp.z) / d.z);
		if (h1(seed * 19.0) < 0.22 && bl.y > 3.1 - 1.6 * h1(seed * 11.0)) col = vec3(0.60, 0.61, 0.60) * (0.8 + 0.2 * step(0.25, fract(bl.y * 12.0))) * (0.15 * (1.0 - night) + 0.35 * lit * night);
		tint = tower_col[clamp(int(cust.w + 0.5) - 6, 0, 2)];
		metal = 0.55;
		col *= mix(vec3(1.0), tint * 2.2, 0.55) * 0.75;
	} else {                                           // a shop or a lobby: one wide room
		bool lobby = kind > 2.5 || cust.z > 2.0;       // a random number above 2 marks a reception
		float depth = lobby ? 5.5 : 4.2;
		float H = kind > 2.5 ? 5.6 : 2.95;
		float X0 = cust.x;
		vec3 hit = box_hit(lp, d, vec3(-40.0, 0.0, -depth), vec3(40.0, H, 0.16), n);
		float X = hit.x + X0;
		float theme = floor(cust.w * 13.0) + floor(cust.y);
		col = lobby ? vec3(0.66, 0.60, 0.50) : mix(vec3(0.80, 0.74, 0.62), vec3(0.62, 0.72, 0.72), h1(theme));
		float tubes = 0.0;
		if (n.y > 0.5) { vec2 g = floor(vec2(X, hit.z) / (lobby ? 1.2 : 0.6)); col = mod(g.x + g.y, 2.0) < 0.5 ? vec3(0.50, 0.46, 0.40) : vec3(0.38, 0.35, 0.31); }
		if (n.y < -0.5) { col = vec3(0.75); vec2 g = abs(fract(vec2(X / 2.4, hit.z / 1.4)) - 0.5); tubes = step(g.x, 0.36) * step(g.y, 0.06); }
		if (n.z > 0.5 && !lobby) {                     // shelves full of things
			float row = floor(hit.y / 0.46);
			float y = fract(hit.y / 0.46);
			float cell = floor(X / 0.17 + h1(row) * 3.0);
			float r = h2(vec2(cell, row + theme));
			if (hit.y < 2.35 && fract(X / 2.7) < 0.93) {
				col = vec3(0.14, 0.10, 0.07);
				if (y < 0.10) col = vec3(0.46, 0.32, 0.20);
				else if (y < 0.10 + 0.35 + 0.42 * r && fract(X / 0.17 + h1(row) * 3.0) > 0.12 && r > 0.10)
					{
						float hue = h2(vec2(floor(cell / 3.0), row));
						col = 0.42 + 0.34 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + hue));
						col = mix(vec3(dot(col, vec3(0.33))), col, 0.45 + 0.45 * r) * mix(0.45, 1.05, h1(hue * 9.0));
					}
			}
		}
		if (n.z > 0.5 && lobby) { col *= 0.85 + 0.15 * step(0.02, fract(X / 1.4)); if (abs(fract(X / 9.6) - 0.5) < 0.14 && hit.y < 2.4) col = vec3(0.30, 0.31, 0.33); }
		float tz = ((lobby ? -3.4 : -2.0) - lp.z) / d.z;    // a counter or a display table
		vec3 s = lp + d * tz;
		float sx = s.x + X0;
		float top = lobby ? 1.05 : 0.92;
		float fx = fract(sx / (lobby ? 11.0 : 4.8));
		if (s.y < top && fx > 0.25 && fx < 0.72 && s.z > hit.z && s.y > 0.0) { col = s.y > top - 0.06 ? vec3(0.70, 0.66, 0.60) : (lobby ? vec3(0.20, 0.14, 0.10) : vec3(0.34, 0.22, 0.14)); hit = s; }
		else if (!lobby && s.y < top + 0.30 * h2(vec2(floor(sx / 0.24), theme)) && fx > 0.25 && fx < 0.72 && s.z > hit.z && s.y > 0.0) { col = 0.42 + 0.22 * cos(6.283 * (vec3(0.1, 0.4, 0.7) + h2(vec2(floor(sx / 0.24), theme + 2.0)))); hit = s; }
		lit = 1.0;
		col *= (day_in * 0.55) * (1.0 - night) * exp(hit.z * 0.30) + (0.13 + (lobby ? 0.36 : 0.62) * night) * mix(lamp, vec3(1.0), 0.45) * exp(hit.z * 0.06);
		col += tubes * vec3(1.0, 0.94, 0.84) * (0.40 + 1.2 * night);
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = tint;
	EMISSION = col * (1.0 - 0.85 * fres);
	METALLIC = metal;
	SPECULAR = 0.65;
	ROUGHNESS = 0.04;
}
