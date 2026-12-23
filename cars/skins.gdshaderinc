// The nine special paints (looks.gd puts this into ink_car.gdshader): skin 1 to 9, in the order of Vehicles.ORDER.
uniform int skin = 0;  // a paint job won at a hard target: 1 web, 2 flames, 3 tiger, 4 blossom, 5 eclipse, 6 hot steel, 7 hornet, 8 dragon, 9 northern lights

float ink_line(float d, float w) { return 1.0 - smoothstep(w * 0.6, w, abs(d)); }

float web(vec2 p, float spokes, float gap) {  // threads out from the middle, and rings hanging slack between them
	float a = atan(p.y, p.x) / 6.28318 * spokes;
	float f = abs(fract(a) - 0.5) * 2.0;  // 1 on a thread, 0 halfway
	float r = length(p);
	float thread = (1.0 - f) * r * 3.14159 / spokes;
	float ring = r * (1.0 + 0.2 * (1.0 - f * f));
	float g = abs(fract(ring / gap + 0.5) - 0.5) * gap;
	return min(thread, r > gap * 0.7 ? g : 1.0);
}

float tongue(float s, float seed, float wide) {
	float far = 0.0;
	for (int i = 0; i < 2; i++) {
		float n = float(i);
		float c = s / (wide * (1.0 - 0.25 * n)) + n * 0.5 + seed;
		float f = 1.0 - abs(fract(c) - 0.5) * 2.0;
		far = max(far, pow(f, 1.6) * (0.5 + 0.5 * hash(vec3(floor(c), seed, n))));
	}
	return far;
}

float petal(vec2 q) {  // how far inside one petal: pointed at the foot, notched at the tip
	float w = 0.42 * sqrt(max(0.0, 1.0 - q.x * q.x)) * (0.75 + 0.35 * q.x);
	return min(w - abs(q.y), 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.22, abs(q.y))) - q.x);
}

float flower(vec2 p, float rad, float turn) {
	float a = atan(p.y, p.x) + turn;
	float f = abs(fract(a / 6.28318 * 5.0) - 0.5) * 2.0;  // 0 at a petal's middle
	float edge = rad * (0.5 + 0.5 * sqrt(max(0.0, 1.0 - f * f)) - 0.17 * (1.0 - smoothstep(0.0, 0.3, f)));
	return edge - length(p);
}

vec2 cracks(vec2 p) {  // how far from the nearest crack, and the plate's own number
	vec2 c = floor(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int x = -1; x < 2; x++) {
		for (int y = -1; y < 2; y++) {
			vec2 g = c + vec2(float(x), float(y));
			float d = length(p - g - 0.5 - 0.8 * (vec2(hash(vec3(g, 3.0)), hash(vec3(g, 7.0))) - 0.5));
			if (d < a) { b = a; a = d; id = hash(vec3(g, 11.0)); } else if (d < b) { b = d; }
		}
	}
	return vec2(b - a, id);
}

vec3 skinned(vec3 obj_, vec3 on_, inout float own) {
	bool top = abs(on_.y) > 0.5;
	vec2 p = top ? obj_.xz : vec2(obj_.x, obj_.y);
	float az = abs(obj_.z);
	float down = top ? az : 0.86 + max(0.0, 0.92 - obj_.y);  // (from the spine out and on down the side)
	float rag = (noise(obj_ * 15.0) - 0.5) * 0.016;
	vec3 c = vec3(1.0);
	if (skin == 1) {
		c = mix(vec3(0.2, 0.17, 0.27), vec3(0.3, 0.2, 0.36), smoothstep(0.3, 0.9, noise(obj_ * 2.0)));
		float d = top ? web(obj_.xz - vec2(1.5, 0.0), 14.0, 0.27) : web(obj_.xy - vec2(-1.95, 0.98), 22.0, 0.24);
		float reach = top ? 1.0 : smoothstep(0.75, 0.35, obj_.x);
		c = mix(c, vec3(0.93, 0.93, 0.95), (1.0 - smoothstep(0.009, 0.016, d + rag * 0.4)) * reach);
		own = 0.3;
		if (obj_.y > 1.1 && top) {  // the widow's mark on the roof
			vec2 q = vec2(abs(obj_.x + 0.3), az);
			float m = min(0.34 - q.x, 0.05 + q.x * 0.62 - q.y) + rag;
			c = m > 0.0 ? vec3(0.86, 0.14, 0.16) : (m > -0.045 ? vec3(0.2, 0.17, 0.27) : c);
		}
	} else if (skin == 2) {
		c = vec3(0.07, 0.43, 0.47);
		float s = (top ? obj_.z : obj_.y * 1.05 + 4.0 * sign(obj_.z)) + 0.06 * sin(obj_.x * 3.6 + (top ? obj_.z * 3.0 : obj_.y * 5.0));
		float inside = obj_.x - 1.75 + (top ? 1.0 : 1.0) * 2.35 * tongue(s, top ? 3.0 : 6.0, 0.36) + rag;
		float hot = inside / 1.5;
		vec3 fire = mix(vec3(0.88, 0.22, 0.12), vec3(0.96, 0.52, 0.12), smoothstep(0.08, 0.3, hot));
		fire = mix(fire, vec3(1.0, 0.82, 0.25), smoothstep(0.32, 0.62, hot));
		fire = mix(fire, vec3(1.0, 0.96, 0.78), smoothstep(0.85, 1.3, hot));
		c = inside > 0.0 ? fire : c;
		c = mix(c, vec3(1.0, 0.95, 0.8), ink_line(inside + 0.02, 0.026) * step(inside, 0.0));
		own = 0.42;
	} else if (skin == 3) {
		c = mix(vec3(0.94, 0.5, 0.13), vec3(0.98, 0.93, 0.82), smoothstep(1.2, 1.42, down + rag * 4.0));
		float lean = 0.32 * down * sign(obj_.x + 0.2) + 0.09 * sin(down * 7.0 + obj_.x * 2.0) + (noise(obj_ * 3.0) - 0.5) * 0.16;
		float u = (obj_.x + lean) / 0.36;
		float id = hash(vec3(floor(u), sign(obj_.z), 4.0));
		float side = down - (id > 0.5 ? 0.0 : 0.16);
		float wide = 0.29 * smoothstep(-0.02, 0.3, side) * smoothstep(1.42 - 0.35 * id, 0.75, side);
		float in_it = wide - abs(fract(u) - 0.5);
		float split = 0.05 - abs(fract(u) - 0.5 + 0.03 * sin(down * 9.0)) - 0.3 * abs(down - 0.72 - 0.2 * id);  // (some of them open in the middle)
		c = mix(c, vec3(0.13, 0.12, 0.15), smoothstep(-0.012, 0.012, in_it) * (1.0 - smoothstep(-0.01, 0.01, split) * step(0.45, id)));
		own = 0.36;
	} else if (skin == 4) {
		float blow = obj_.x + (noise(obj_ * vec3(1.2, 4.0, 4.0)) - 0.5) * 1.3;
		c = mix(vec3(0.98, 0.84, 0.85), vec3(0.64, 0.16, 0.36), smoothstep(-1.6, 1.4, blow));
		own = 0.36;
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			vec2 sz = vec2(0.34 - 0.07 * n);
			vec2 q = (top ? p : p + vec2(0.0, 5.0 * sign(obj_.z))) + n * 0.37;
			vec2 g = floor(q / sz);
			float pick = hash(vec3(g, 5.0 + n));
			if (pick < 0.62) {
				vec2 w = q - (g + 0.5 + 0.35 * (vec2(hash(vec3(g, 8.0)), hash(vec3(g, 9.0))) - 0.5)) * sz;
				float t = 6.28 * hash(vec3(g, 12.0 + n));
				w = vec2(w.x * cos(t) + w.y * sin(t), w.y * cos(t) - w.x * sin(t)) / (0.105 - 0.018 * n);
				float m = petal(w);
				vec3 leaf = pick < 0.3 ? vec3(1.0, 0.95, 0.94) : (blow > 0.0 ? vec3(0.98, 0.76, 0.8) : vec3(0.86, 0.36, 0.5));
				c = m > 0.0 ? mix(leaf, leaf * 0.72, ink_line(m, 0.09)) : c;
			}
		}
		float f = -1.0;
		vec2 at = vec2(0.0);
		if (top) {
			vec3 F[5] = vec3[](vec3(1.35, 0.3, 0.36), vec3(0.98, -0.42, 0.25), vec3(-0.62, -0.12, 0.42), vec3(-1.62, 0.42, 0.3), vec3(1.88, -0.3, 0.2));
			for (int i = 0; i < 5; i++) { float m = flower(obj_.xz - F[i].xy, F[i].z, float(i)); if (m > f) { f = m; at = (obj_.xz - F[i].xy) / F[i].z; } }
		} else {
			vec3 F[3] = vec3[](vec3(0.25, 0.55, 0.27), vec3(-0.35, 0.72, 0.17), vec3(-2.0, 0.62, 0.2));
			for (int i = 0; i < 3; i++) { float m = flower(obj_.xy - F[i].xy, F[i].z, float(i)); if (m > f) { f = m; at = (obj_.xy - F[i].xy) / F[i].z; } }
		}
		if (f > -0.014) {
			c = mix(vec3(0.96, 0.62, 0.7), vec3(1.0, 0.95, 0.94), smoothstep(0.1, 0.55, length(at)));
			c = length(at) < 0.13 ? vec3(0.95, 0.74, 0.25) : c;
			c = mix(c, vec3(0.45, 0.1, 0.25), ink_line(f, 0.013) * 0.85);
		}
	} else if (skin == 5) {
		c = vec3(0.085, 0.08, 0.125);
		own = 0.3;
		vec2 q = obj_.xz - vec2(-0.32, 0.0);
		float r = length(q);
		if (top) {  // the sun's crown round the black moon: silver streamers, a thin ring of red fire at the edge
			vec2 u = q / max(r, 0.001);
			float ray = noise(vec3(u * 6.0, 2.0)) * 0.55 + noise(vec3(u * 17.0, 5.0)) * 0.45;
			float far = 0.75 + 3.4 * smoothstep(0.42, 0.78, ray);
			float light = pow(clamp((far - r) / (far - 0.4), 0.0, 1.0), 0.8);
			c = mix(c, vec3(0.45, 0.5, 0.68), smoothstep(0.06, 0.3, light));
			c = mix(c, vec3(0.97, 0.97, 0.95), smoothstep(0.32, 0.72, light));
			own = mix(own, 0.65, smoothstep(0.1, 0.5, light));
			if (r < 0.5 + rag) { c = vec3(0.93, 0.2, 0.24); own = 0.8; }
			if (r < 0.43 + rag) { c = vec3(0.05, 0.045, 0.08); own = 0.6; }
		} else {
			float y = obj_.y - 0.56 - 0.1 * sin(obj_.x * 1.5 + 0.5);
			float streak = noise(vec3(obj_.x * 2.2, obj_.y * 26.0, 3.0));
			float w = 0.16 * smoothstep(2.2, 0.2, abs(obj_.x + 0.1)) * streak * 1.5 - abs(y);
			c = w > 0.0 ? mix(vec3(0.45, 0.5, 0.68), vec3(0.97, 0.97, 0.95), smoothstep(0.02, 0.07, w)) : c;
			float red = 0.014 * smoothstep(2.1, 1.4, abs(obj_.x)) - abs(y);
			c = red > 0.0 ? vec3(0.93, 0.2, 0.24) : c;
			own = w > 0.0 ? 0.6 : own;
		}
	} else if (skin == 6) {
		vec2 q = (top ? p : p + vec2(0.0, 7.0 * sign(obj_.z))) * 3.1 + (vec2(noise(obj_ * 6.0), noise(obj_ * 6.0 + 9.0)) - 0.5) * 0.5;
		vec2 k2 = cracks(q);
		float heat = 0.35 + 0.65 * smoothstep(-2.0, 2.0, obj_.x + (noise(obj_ * 1.7) - 0.5) * 2.2);  // (hottest at the point)
		vec3 plate = mix(vec3(0.15, 0.145, 0.165), vec3(0.27, 0.25, 0.27), k2.y);
		plate = mix(plate, vec3(0.5, 0.1, 0.07), smoothstep(0.42, 0.1, k2.x) * heat);
		float w = 0.07 + 0.12 * heat;
		float hot = 1.0 - smoothstep(w * 0.75, w, k2.x);
		vec3 fire = mix(vec3(0.95, 0.32, 0.08), vec3(1.0, 0.85, 0.42), smoothstep(w, 0.02, k2.x) * heat);
		c = mix(plate, fire, hot);
		own = mix(0.25, 0.92, hot);
	} else if (skin == 7) {
		c = vec3(0.98, 0.76, 0.12);
		float v = obj_.x + (top ? az * 0.75 : 0.62 + (0.95 - obj_.y) * 0.35) + rag * 1.6;
		float u = v / 0.52;
		float band = 0.235 - abs(fract(u) - 0.5);
		band = obj_.x > 1.55 ? 0.1 - az + 0.25 * (obj_.x - 1.55) : band;
		c = band > 0.0 ? vec3(0.13, 0.125, 0.15) : c;
		c = mix(c, vec3(1.0, 0.95, 0.72), ink_line(band + 0.045, 0.03));
		own = band > 0.0 ? 0.2 : 0.42;
	} else if (skin == 8) {
		vec2 q = vec2(obj_.x, down) / vec2(0.2, 0.22);
		float near = 9.0;
		float deep = 0.0;
		for (int i = 0; i < 2; i++) {
			vec2 w = q + vec2(0.5) * float(i);
			vec2 g = fract(w) - vec2(0.78, 0.5);
			float ring = length(g * vec2(0.86, 1.0)) - 0.5;
			if (g.x < 0.0 && abs(ring) < near) { near = abs(ring); }
			deep = max(deep, g.x < 0.0 && ring < 0.0 ? -ring : 0.0);
		}
		c = mix(vec3(0.03, 0.3, 0.25), vec3(0.14, 0.62, 0.42), smoothstep(0.0, 0.4, deep));
		c = mix(c, vec3(0.93, 0.74, 0.3), 1.0 - smoothstep(0.045, 0.085, near));
		float belly = down - 1.3 + rag;
		if (belly > 0.0) { c = mix(vec3(0.95, 0.83, 0.55), vec3(0.6, 0.38, 0.14), ink_line(fract(obj_.x / 0.16) - 0.5, 0.12)); }
		c = mix(c, vec3(0.1, 0.16, 0.14), ink_line(belly, 0.02));
		if (top) {  // its mane, down the spine
			float lock = tongue(obj_.x * 0.9 + az * 1.5, 7.0, 0.3);
			float m = 0.085 + 0.3 * lock * smoothstep(2.3, 1.2, obj_.x) - az + rag;
			c = m > 0.0 ? mix(vec3(0.82, 0.16, 0.13), vec3(0.98, 0.66, 0.2), smoothstep(0.05, 0.16, m)) : c;
			c = mix(c, vec3(0.13, 0.1, 0.1), ink_line(m, 0.014) * 0.9);
		}
		own = 0.36;
	} else if (skin == 9) {
		c = mix(vec3(0.07, 0.1, 0.24), vec3(0.12, 0.17, 0.36), noise(obj_ * 1.5));
		own = 0.35;
		vec2 g = floor(p / 0.15);
		float star = 0.012 - length(p - (g + 0.5 + 0.6 * (vec2(hash(vec3(g, 5.0)), hash(vec3(g, 8.0))) - 0.5)) * 0.15);
		c = star > 0.0 && hash(vec3(g, 3.0)) > 0.55 ? vec3(1.0, 0.97, 0.88) : c;
		float s = top ? obj_.z : (obj_.z > 0.0 ? 1.0 : -1.0) * (0.86 + 0.92 - obj_.y);
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			float mid = -0.62 + 0.62 * n + 0.2 * sin(obj_.x * 1.7 + n * 2.1) + 0.08 * sin(obj_.x * 4.3 + n);
			float h = (s - mid) * (n == 1.0 ? -1.0 : 1.0);  // (each curtain bright at its hem, thinning away)
			float strand = 0.55 + 0.45 * noise(vec3(obj_.x * 16.0, n, 2.0));
			float veil = smoothstep(-0.015, 0.02, h) * smoothstep(0.52 * strand + 0.08, 0.0, h);
			vec3 hue = mix(vec3(0.3, 0.98, 0.62), vec3(0.62, 0.3, 0.86), smoothstep(0.04, 0.4, h));
			c = mix(c, hue, veil * 0.95);
			own = max(own, veil * 0.75);
		}
		if (!top) {  // and along its sides, rising from the sills
			float h = obj_.y - 0.42 - 0.09 * sin(obj_.x * 2.1 + 1.0) - 0.04 * sin(obj_.x * 5.7);
			float strand = 0.5 + 0.5 * noise(vec3(obj_.x * 15.0, 4.0, 2.0));
			float veil = smoothstep(-0.012, 0.02, h) * smoothstep(0.42 * strand + 0.06, 0.0, h);
			c = mix(c, mix(vec3(0.3, 0.98, 0.62), vec3(0.62, 0.3, 0.86), smoothstep(0.03, 0.3, h)), veil * 0.95);
			own = max(own, veil * 0.75);
		}
	}
	return c;
}

const vec3 RIMS[10] = vec3[](vec3(0.8), vec3(0.8, 0.16, 0.18), vec3(1.0, 0.82, 0.3), vec3(0.96, 0.93, 0.86), vec3(0.97, 0.78, 0.82), vec3(0.9, 0.91, 0.95), vec3(0.32, 0.31, 0.34), vec3(0.98, 0.78, 0.15), vec3(0.93, 0.74, 0.3), vec3(0.45, 0.9, 0.7));

