shader_type spatial;
// A car painted like the rest of the page: flat watercolour washes in two or three tones, cool shade, the
// pigment's grain, hatching in the darkest shade. The light is fixed (from the page's top left, as the ink
// buildings are lit), so the car looks the same in the sprite sheets and the close look.
// UV.x says what the part is: 0 paint, 1 glass, 2 dark trim, 3 ink line, 4 metal, 5 flat colour (lamps).
render_mode unshaded, cull_disabled;

uniform vec3 sun = vec3(-0.5, 1.15, -0.72);
uniform vec3 ink = vec3(0.15, 0.15, 0.19);
uniform vec3 paper = vec3(0.97, 0.95, 0.9);
uniform bool livery = false;  // painted stripes over the top and a brushed swoosh down each side
uniform bool clouds = false;  // clouds drifting up its sides and over its tail, a pale sun on the bonnet
uniform bool bolts = false;  // a stroke of lightning down each side and one over the top
uniform bool moon = false;  // the moon and its rabbit on the roof, moonlight along its sides, mist and stars over the top
uniform bool gale = false;  // its paint blown off towards the back, in flecks: teal, then coral, then the cream under them
uniform bool koi = false;  // a koi from above: white, patches of red and of ink, the net of its scales down the back
uniform vec2 siren = vec2(0.0);  // its light bar: how bright the red side is now, and the blue
uniform bool wolf = false;  // a patrol car's black and white, torn one into the other like fur, and a mane down its back
uniform bool toy = false;  // a toy's paint: thin stripes down its sides, and all of it knocked off to the metal at the corners
uniform bool buggy = false;  // a racing buggy: white, red splintering forward out of its tail, a black bonnet with a broken stripe
uniform bool steel = false;  // a sword: black lacquer above, the bare blade below, the wavy line of its tempering between
uniform vec3 stripe_col = vec3(1.0);
uniform vec3 swoosh_col = vec3(1.0, 0.4, 0.3);

uniform vec3 part_at = vec3(0.0);  // (a part that moves by itself: where it sits on the car, so the paint runs on over it)

varying vec3 obj;
varying vec3 wn;
varying vec3 on;
varying vec3 from_mid;  // (from the cabin's middle, as the car stands in the world)

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float puff(float u, float s) {  // a row of rounded tops
	float c = fract(u / s) - 0.5;
	return sqrt(max(0.0, 0.25 - c * c)) * s;
}

// The Kumo's paint: how far inside the cloud (over 0), and the dusk behind it, in metres.
vec3 cloudy(vec3 base, float inside, float behind) {
	vec3 c = inside > 0.0 ? stripe_col : (behind > 0.0 ? swoosh_col : base);
	return mix(c, ink, (1.0 - smoothstep(0.004, 0.011, abs(inside))) * 0.75);
}

// How far inside a bolt of lightning p is (over 0), in metres: from its sharp end a to its sharp end d, b-c and e-f the notches.
float bolt(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d, vec2 e, vec2 f) {
	vec2 v[6] = vec2[](a, b, c, d, e, f);
	float best = dot(p - v[0], p - v[0]);
	float s = -1.0;
	for (int i = 0, j = 5; i < 6; j = i, i++) {
		vec2 g = v[j] - v[i];
		vec2 w = p - v[i];
		vec2 q = w - g * clamp(dot(w, g) / dot(g, g), 0.0, 1.0);
		best = min(best, dot(q, q));
		bvec3 c3 = bvec3(p.y >= v[i].y, p.y < v[j].y, g.x * w.y > g.y * w.x);
		if (all(c3) || all(not(c3))) {
			s = -s;
		}
	}
	return s * sqrt(best);
}

float side_bolt(vec2 p) {
	return bolt(p, vec2(2.05, 0.74), vec2(-0.5, 0.87), vec2(-0.2, 0.67), vec2(-2.15, 0.6), vec2(0.5, 0.4), vec2(0.2, 0.6));
}

float top_bolt(vec2 p) {
	return bolt(p, vec2(2.2, -0.62), vec2(-0.24, 0.44), vec2(-0.08, 0.02), vec2(-2.2, 0.62), vec2(0.24, -0.44), vec2(0.08, -0.02));
}

float pill(vec2 p, vec2 a, vec2 b, float rad) {
	vec2 e = b - a;
	return rad - length(p - a - e * clamp(dot(p - a, e) / dot(e, e), 0.0, 1.0));
}

// The rabbit that Japan sees in the moon, sitting, its ears laid back: how far inside it p is (p.y up, 1 the moon's radius).
float rabbit(vec2 p) {
	float d = pill(p, vec2(-0.2, -0.3), vec2(0.02, -0.24), 0.27);  // its back
	d = max(d, pill(p, vec2(0.02, -0.2), vec2(0.18, 0.02), 0.17));  // chest
	d = max(d, pill(p, vec2(0.22, 0.14), vec2(0.34, 0.1), 0.145));  // head
	d = max(d, pill(p, vec2(0.16, 0.24), vec2(-0.1, 0.64), 0.07));  // ears
	d = max(d, pill(p, vec2(0.26, 0.26), vec2(0.14, 0.72), 0.065));
	d = max(d, pill(p, vec2(0.12, -0.34), vec2(0.28, -0.5), 0.07));  // paws
	d = max(d, pill(p, vec2(-0.2, -0.52), vec2(0.08, -0.52), 0.07));
	return max(d, 0.09 - length(p - vec2(-0.5, -0.36)));  // tail
}

// Bands of mist as the old prints draw them: long bars with round ends, one tucked under the next.
float mist(vec2 p) {
	float d = pill(p, vec2(0.95, -0.5), vec2(1.72, -0.5), 0.055);
	d = max(d, pill(p, vec2(1.3, -0.39), vec2(2.3, -0.39), 0.055));
	d = max(d, pill(p, vec2(1.75, 0.3), vec2(2.4, 0.3), 0.05));
	d = max(d, pill(p, vec2(1.9, 0.4), vec2(2.4, 0.4), 0.05));
	d = max(d, pill(p, vec2(-1.62, 0.52), vec2(-2.4, 0.52), 0.06));
	d = max(d, pill(p, vec2(-1.86, 0.4), vec2(-2.4, 0.4), 0.06));
	return max(d, pill(p, vec2(-1.7, -0.6), vec2(-2.1, -0.6), 0.05));
}

// One layer of flecks lying along the car (p.x along it): which one is here (z its own number), how far inside it (x), 0 or less outside.
vec2 fleck(vec2 p, vec2 size, float seed, float lots) {
	float row = floor(p.y / size.y);
	p.x += hash(vec3(row, seed, 1.0)) * size.x;
	vec2 c = vec2(floor(p.x / size.x), row);
	float pick = hash(vec3(c, seed));
	if (pick > lots) {
		return vec2(-1.0, 0.0);
	}
	float big = 0.55 + 0.45 * hash(vec3(c, seed + 2.0));
	vec2 q = (p - (c + 0.5) * size) / (size * 0.5 * big);
	q.y += q.x * (hash(vec3(c, seed + 5.0)) - 0.5) * 0.9;  // (none of them quite straight)
	float fat = 1.0 - 0.35 * q.x;  // (blunt in front, thin behind)
	return vec2(1.0 - length(vec2(q.x, q.y * 1.25 / fat)), hash(vec3(c, seed + 9.0)));
}

float patch_at(vec3 p, vec3 c, vec3 size, float turn) {  // a blot: how far inside it, its edge left to wander
	vec3 q = p - c;
	q.xz = vec2(q.x * cos(turn) + q.z * sin(turn), q.z * cos(turn) - q.x * sin(turn));
	return 1.0 - length(q / size);
}

float fur(float across, float seed) {  // how far a lock of fur reaches, by where it grows: each its own length, drawn to a point
	float far = 0.0;
	for (int i = 0; i < 2; i++) {
		float n = float(i);
		float wide = 0.085 - 0.03 * n;
		float c = across / wide + n * 0.5 + seed;
		float f = abs(fract(c) - 0.5) * 2.0;
		far = max(far, (1.0 - f) * (0.12 + 0.42 * hash(vec3(floor(c), seed, n))));
	}
	return far;
}

float splinter(float across, float seed, float wide) {  // long sharp teeth, no two alike: how far one reaches here
	float far = 0.0;
	for (int i = 0; i < 2; i++) {
		float n = float(i);
		float c = across / (wide * (1.0 - 0.35 * n)) + n * 0.45 + seed;
		float f = fract(c);
		float lean = 0.25 + 0.5 * hash(vec3(floor(c), seed, 4.0));
		far = max(far, (f < lean ? f / lean : (1.0 - f) / (1.0 - lean)) * (0.35 + 0.65 * hash(vec3(floor(c), seed, n))));
	}
	return far;
}

void vertex() {
	obj = VERTEX + part_at;
	on = NORMAL;
	from_mid = (MODEL_MATRIX * vec4(obj - vec3(-0.3, 0.55, 0.0), 0.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	int k = int(UV.x + 0.5);
	vec3 base = COLOR.rgb;
	float grain = noise(obj * 4.0) * 0.6 + noise(obj * 13.0) * 0.4;
	if (k == 0 && livery) {  // (brushed on: the edges a little ragged)
		float rag = noise(obj * 22.0) - 0.5;
		float az = abs(obj.z);
		if (abs(on.z) < 0.55 && az > 0.075 + rag * 0.02 && az < 0.185 + rag * 0.02) {
			base = stripe_col;
		}
		if (abs(on.z) >= 0.55) {
			float yc = 0.5 + 0.08 * sin(obj.x * 1.7 + 0.9);
			float hw = 0.085 * smoothstep(-2.2, -0.9, obj.x) * smoothstep(2.25, 1.0, obj.x);
			if (abs(obj.y - yc) < hw + rag * 0.025) {
				base = swoosh_col;
			}
		}
	}
	if (k == 0 && clouds) {
		float rag = (noise(obj * 14.0) - 0.5) * 0.016;
		if (abs(on.z) >= 0.55 && obj.y < 0.9) {
			float foot = 0.27 + 0.3 * smoothstep(0.9, -1.9, obj.x) + rag;
			float top = foot + max(puff(obj.x + 0.1, 0.46) * 0.75, puff(obj.x + 0.31, 0.3) * 0.8);
			float back = foot + 0.06 + max(puff(obj.x + 0.34, 0.5) * 0.8, puff(obj.x, 0.34) * 0.7);
			base = cloudy(base, top - obj.y, back - obj.y);
		} else if (obj.x > 0.85) {
			float sun_r = length(vec2(obj.x - 1.5, obj.z)) + rag;
			base = cloudy(base, on.y > 0.5 ? 0.36 - sun_r : -1.0, on.y > 0.5 ? 0.41 - sun_r : -1.0);
		} else if (obj.x < -1.2) {
			float edge = -1.86 + rag;
			float front = edge + max(puff(obj.z + 0.16, 0.44) * 0.8, puff(obj.z + 0.4, 0.3) * 0.7);
			base = cloudy(base, front - obj.x, front + 0.07 - obj.x);
		}
	}
	if (k == 0 && bolts) {
		float rag = (noise(obj * 16.0) - 0.5) * 0.014;
		float inside = -1.0;
		float behind = -1.0;
		if (abs(on.z) >= 0.55) {
			inside = side_bolt(obj.xy);
			behind = max(inside + 0.02, side_bolt(obj.xy + vec2(0.06, 0.05)));
		} else if (on.y > 0.5) {
			inside = top_bolt(obj.xz);
			behind = max(inside + 0.02, top_bolt(obj.xz + vec2(0.09, 0.07)));
		}
		base = cloudy(base, inside + rag, behind + rag);
	}
	float own = 0.0;  // how much a painted light shines by itself, even in the shade
	if (k == 0 && moon) {
		float rag = (noise(obj * 16.0) - 0.5) * 0.012;
		if (abs(on.z) >= 0.55) {
			// moonlight low along the sides, where the grass stands: one soft wash, its edge uneven, as wet paint dries
			float edge = 0.47 + 0.09 * sin(obj.x * 1.9 + 0.6) + 0.05 * sin(obj.x * 4.7) + rag * 1.5;
			float wash = smoothstep(0.012, -0.012, obj.y - edge);
			base = mix(base, swoosh_col * 0.62, wash * 0.8);
			own = wash * 0.4;
		} else if (obj.y > 1.12 && on.y > 0.3) {
			vec2 p = vec2(obj.z, obj.x + 0.36) / 0.43;  // (its feet to the back of the car)
			float m = 1.0 - length(p) + rag * 2.0;
			if (m > 0.0) {
				base = stripe_col;
				float sea = max(0.17 - length(p - vec2(-0.55, 0.3)), 0.1 - length(p - vec2(0.62, -0.3)));
				base = mix(base, base * vec3(0.9, 0.86, 0.9), smoothstep(0.0, 0.02, sea));
				float rab = rabbit(p) + rag * 1.5;
				base = mix(base, vec3(0.36, 0.33, 0.6), smoothstep(-0.01, 0.01, rab));
				base = mix(base, stripe_col, smoothstep(0.0, 0.01, 0.028 - length(p - vec2(0.33, 0.15))));  // its eye
				base = mix(base, ink, (1.0 - smoothstep(0.01, 0.03, m)) * 0.8);
			} else if (m > -0.17) {
				base = mix(base, swoosh_col, 0.75);  // (its glow)
			}
		} else if (on.y > 0.5) {
			float in_mist = obj.x < 2.26 ? mist(obj.xz) + rag * 0.6 : -1.0;
			vec2 cell = floor(obj.xz / 0.17);
			float pick = hash(vec3(cell, 3.0));
			vec2 q = abs(obj.xz - (cell + 0.5 + 0.5 * (vec2(hash(vec3(cell, 5.0)), hash(vec3(cell, 8.0))) - 0.5)) * 0.17);
			float star = pick > 0.86 ? 0.2 - sqrt(q.x) - sqrt(q.y) : (pick > 0.5 ? 0.014 - length(q) : -1.0);
			base = star > 0.0 ? stripe_col : base;
			base = cloudy(base, -1.0, in_mist);
			base = mix(base, ink, (1.0 - smoothstep(0.003, 0.009, abs(in_mist))) * 0.6);
		}
	}
	if (k == 0 && gale) {
		vec3 q3 = vec3(obj.x * 1.6, obj.y * 9.0, obj.z * 9.0);
		float torn = (noise(q3) - 0.5) * 1.15 + (noise(q3 * vec3(2.6, 2.4, 2.4)) - 0.5) * 0.5;  // (torn in long strips, as the air runs)
		float at = obj.x + 0.62 + 0.5 * smoothstep(0.75, 0.35, obj.y) + torn;  // (it holds on longest up the middle)
		float wide = 0.3 + 0.25 * noise(q3 * 0.7 + 9.0);  // (how much coral shows between)
		if (at > 0.0 && on.y > 0.35) {  // a brushed stripe off to one side, wandering, a thin coral one beside it
			float z = obj.z - 0.27 + 0.03 * sin(obj.x * 1.4) + (noise(vec3(obj.x * 3.0, obj.z * 40.0, 2.0)) - 0.5) * 0.035;
			base = abs(z) < 0.085 ? stripe_col : (abs(z + 0.145) < 0.022 ? swoosh_col : base);
		}
		base = at > 0.0 ? base : (at > -wide ? swoosh_col : stripe_col);
		base = mix(base, ink, (1.0 - smoothstep(0.006, 0.02, min(abs(at), abs(at + wide)))) * 0.6);
		vec2 p = abs(on.y) > 0.6 ? obj.xz : vec2(obj.x, obj.y + 7.0 * sign(obj.z));
		float back = smoothstep(0.45, -0.25, at) * (1.0 - 0.88 * smoothstep(-0.45, -1.5, at + 0.5 * (noise(obj * 3.0) - 0.5)));
		for (int i = 0; i < 3; i++) {
			float n = float(i);
			vec2 f = fleck(p + vec2(0.0, n * 0.031), vec2(0.46, 0.13) * (1.0 - 0.3 * n), 3.0 + n * 11.0, (0.34 + 0.14 * n) * back);
			if (f.x > 0.0) {
				vec3 bit = at < -wide ? (f.y < 0.58 ? COLOR.rgb : (f.y < 0.9 ? swoosh_col : ink * 1.2)) : (f.y < 0.6 ? stripe_col : swoosh_col);
				base = mix(bit, ink, (1.0 - smoothstep(0.06, 0.2, f.x)) * 0.5);
			}
		}
	}
	if (k == 0 && koi) {
		float wander = (noise(obj * 2.6 + 4.0) - 0.5) * 0.85 + (noise(obj * 8.0) - 0.5) * 0.28;
		float red = patch_at(obj, vec3(1.5, 0.75, 0.08), vec3(0.62, 0.6, 0.62), 0.3);
		red = max(red, patch_at(obj, vec3(-0.12, 1.25, -0.2), vec3(0.5, 0.6, 0.55), -0.35));
		red = max(red, patch_at(obj, vec3(-1.5, 1.1, 0.34), vec3(0.62, 0.7, 0.62), 0.5));
		red += wander;
		float sumi = patch_at(obj, vec3(0.86, 0.85, -0.66), vec3(0.42, 0.36, 0.26), 0.5);
		sumi = max(sumi, patch_at(obj, vec3(-0.75, 0.85, 0.82), vec3(0.55, 0.3, 0.3), 0.15));
		sumi = max(sumi, patch_at(obj, vec3(-1.75, 1.0, -0.6), vec3(0.42, 0.45, 0.28), -0.4));
		sumi = max(sumi, patch_at(obj, vec3(1.95, 0.7, 0.5), vec3(0.22, 0.25, 0.16), 0.6));
		sumi = max(sumi, patch_at(obj, vec3(-0.85, 1.35, -0.26), vec3(0.4, 0.3, 0.2), 0.35));  // (one across the white of the roof)
		sumi += (noise(obj * 4.5 + 11.0) - 0.5) * 0.9 + (noise(obj * 13.0) - 0.5) * 0.3;
		base = mix(base, vec3(0.8, 0.84, 0.9), smoothstep(0.62, 0.3, obj.y) * 0.5);  // (a cooler belly)
		own = 0.38;
		float lay = smoothstep(-0.2, 0.02, red);  // the red breathed out thin at its edge, then full
		base = mix(base, mix(vec3(0.97, 0.72, 0.6), swoosh_col, smoothstep(0.0, 0.05, red)), lay * smoothstep(-0.2, -0.02, red));
		base = mix(base, swoosh_col * vec3(0.82, 0.7, 0.7), smoothstep(0.35, 0.7, red) * 0.55);  // (deeper in the middle)
		// scales: rows of arcs, each half over the next, plainest down the back
		vec2 p = (abs(on.y) > 0.5 ? obj.xz : vec2(obj.x, obj.y)) / vec2(0.105, 0.125);
		float nearest = 9.0;
		for (int i = 0; i < 2; i++) {
			vec2 q = p + vec2(0.5, 0.5) * float(i);
			vec2 c = fract(q) - vec2(0.75, 0.5);
			nearest = min(nearest, c.x < 0.0 ? abs(length(c * vec2(0.85, 1.0)) - 0.5) : 9.0);
		}
		float back = smoothstep(0.78, 0.98, obj.y) * smoothstep(1.35, 0.7, obj.x) * (0.55 + 0.45 * noise(obj * 3.0));
		base = mix(base, mix(base * 0.55, ink, 0.25), (1.0 - smoothstep(0.03, 0.1, nearest)) * back * 0.5);
		base = mix(base, stripe_col, smoothstep(-0.015, 0.02, sumi));
		base = mix(base, base * 1.5 + 0.04, smoothstep(0.5, 0.62, noise(obj * vec3(5.0, 24.0, 24.0))) * smoothstep(0.02, 0.1, sumi) * 0.5);  // (ink brushed thin)
	}
	if (k == 0 && wolf) {
		float s = abs(on.y) > 0.55 ? obj.z : obj.y * 1.1 + 3.0 * sign(obj.z);
		float bend = 0.05 * sin(obj.x * 5.0 + s * 3.0) + (noise(obj * 9.0) - 0.5) * 0.03;  // (no lock quite straight)
		float front = 0.5 - obj.x + bend * 0.5 - 0.3 * fur(s + bend, 3.0) ;  // the white begins behind the front wheels,
		float behind = obj.x + 1.12 + fur(s + bend, 8.0) * 1.25;  // and streams back into the black
		float white = min(front, behind);
		float under = min(0.56 - obj.x + bend - 0.3 * fur(s + bend, 5.0), obj.x + 1.3 + fur(s + bend + 0.03, 12.0) * 1.4);  // (grey between)
		vec3 coat = base;
		base = under > 0.0 ? swoosh_col : base;
		base = white > 0.0 ? stripe_col : base;
		base = mix(base, ink, (1.0 - smoothstep(0.004, 0.014, abs(white))) * 0.6);
		if (on.y > 0.5) {  // the mane: ink over the white, silver over the black
			float az = abs(obj.z + 0.02 * sin(obj.x * 3.0));
			float lock = fur(obj.x * 0.8 + az * 1.6 + (obj.z > 0.0 ? 0.0 : 5.0), 17.0);
			float m = 0.075 + lock * 0.42 * smoothstep(2.3, 0.4, obj.x) + (white > 0.0 ? 0.0 : 0.05 * smoothstep(2.35, 1.6, obj.x) + lock * 0.16 * smoothstep(2.35, 1.9, obj.x)) - az;
			vec3 hair = white > 0.0 ? coat : (under > 0.0 ? coat : mix(swoosh_col * 1.3, stripe_col, 0.55));
			float strand = noise(vec3(obj.x * 3.0, 1.0, obj.z * 60.0));
			base = mix(base, hair, smoothstep(0.0, 0.01, m) * (white > 0.0 || strand > 0.3 ? 1.0 : 0.0));
		}
		// single hairs brushed over the black
		float hair2 = smoothstep(0.7, 0.76, noise(vec3(obj.x * 4.0 + bend * 6.0, s * 48.0, 4.0)));
		base = under <= 0.0 ? mix(base, vec3(0.36, 0.38, 0.45), hair2 * 0.55) : base;
		own = white > 0.0 ? 0.3 : 0.12;
	}
	if (k == 0 && toy) {
		float rough = (noise(obj * 5.5 + 3.0) - 0.5) * 1.1 + (noise(obj * 15.0) - 0.5) * 0.55 + (noise(obj * 38.0) - 0.5) * 0.2;
		own = 0.42;
		float side = step(0.7, abs(on.z));
		// the stripes: three thin ones over a broad one that sweeps up towards the back of the door
		float sweep = obj.y - 0.02 * sin(obj.x * 2.0);
		float gone = noise(obj * vec3(4.0, 30.0, 4.0)) * 0.6 + noise(obj * 9.0) * 0.4;
		if (side > 0.5 && gone > 0.36) {
			float thin = min(min(abs(sweep - 0.79), abs(sweep - 0.75)), abs(sweep - 0.71));
			base = thin < 0.0095 ? mix(swoosh_col, vec3(1.0, 0.55, 0.15), 0.4) : base;
			float low = 0.5 + 0.1 * smoothstep(0.9, 0.1, obj.x);
			base = abs(sweep - low) < 0.055 && obj.x > 0.0 && obj.x < 1.1 ? swoosh_col * vec3(0.95, 0.75, 0.7) : base;
		}
		// where hands and floors have had it: the roof nearly all, the nose's edge, over the wheels, the corners of the tail
		float w = -0.62;
		w = max(w, mix(-0.62, 0.2, smoothstep(1.46, 1.56, obj.y)));
		w = max(w, 0.2 - abs(obj.x - 2.4) * 4.2 - 1.5 * max(0.0, 0.72 - obj.y));
		w = max(w, 0.14 - abs(length(obj.xy - vec2(1.5, 0.36)) - 0.52) * 3.0 - 0.25 * step(obj.x, 1.2) - 3.0 * (1.0 - side));
		w = max(w, 0.12 - length(vec3(obj.x - 0.72, (obj.y - 0.72) * 1.3, (abs(obj.z) - 0.95))) * 1.7);
		w = max(w, 0.16 - length(vec2(obj.x + 2.1, obj.y - 0.8)) * 1.9 - 9.0 * max(0.0, 0.88 - abs(obj.z)));
		w = max(w, 0.08 - length(vec2(obj.x + 2.38, obj.y - 1.02)) * 6.0);
		w = max(w, -0.36 - 7.0 * abs(obj.y - 1.025) - 9.0 * step(-0.15, obj.x));  // (the bed's rail)
		w = max(w, -0.3 - 9.0 * abs(abs(obj.z) - 0.93) - 5.0 * abs(obj.y - 0.93));
		float off = w + rough;
		vec3 metal = stripe_col * (0.9 + 0.25 * noise(obj * vec3(6.0, 40.0, 40.0)));
		base = mix(base, metal, smoothstep(-0.008, 0.012, off));
		base = mix(base, ink, (1.0 - smoothstep(0.012, 0.045, abs(off))) * 0.5);  // (the edge of the paint, thick enough to see)
	}
	if (k == 0 && buggy) {
		float rag = (noise(obj * 15.0) - 0.5) * 0.03 + (noise(obj * 40.0) - 0.5) * 0.012;  // (brushed on by hand)
		float az = abs(obj.z);
		float sd = sign(obj.z);
		bool roof = obj.y > 1.08;
		own = 0.34;
		float edge = 1.0;  // how near a painted edge is, for its ink
		if (!roof && base.r > 0.5) {  // the pods
			float s = abs(on.y) > 0.6 ? az : 1.15 - obj.y * 0.9;
			float red = -0.72 + 0.95 * splinter(s + rag, 3.0 + sd, 0.17) - obj.x + rag;
			float low = 0.45 - obj.y + rag + 0.1 * splinter(obj.x * 0.6, 2.0, 0.2) - 4.0 * max(0.0, abs(obj.x + 0.45) - 0.65);
			red = max(red, low);
			float black = obj.x - 1.22 + 0.75 * splinter(s + rag + 0.05, 9.0 + sd, 0.15) + rag;
			base = red > 0.0 ? swoosh_col : base;
			base = black > 0.0 ? vec3(0.13, 0.135, 0.16) : base;
			edge = min(abs(red), abs(black));
			own = black > 0.0 ? 0.15 : 0.36;
		} else if (!roof) {  // the bonnet
			float gap = step(0.35, fract(obj.x * 6.5 + 0.2)) + step(obj.x, 1.62);  // (breaking into dashes down the nose)
			float stripe = min(0.1 - 0.035 * smoothstep(0.4, 2.2, obj.x) - abs(az - 0.015) , az - 0.014) + rag * 0.5;
			bool on_it = stripe > 0.0 && gap > 0.5 && on.y > 0.4 && obj.x < 2.1;
			float sliver = 0.034 * smoothstep(1.45, 0.9, obj.x) * smoothstep(0.35, 0.5, obj.x) - abs(az - 0.245 + 0.05 * (obj.x - 0.4)) + rag * 0.4;
			base = on_it ? stripe_col : (sliver > 0.0 && on.y > 0.3 ? swoosh_col : base);
			own = on_it ? 0.36 : 0.15;
		} else if (base.b > 0.5) {  // the roof: a red band between two pale ones
			float band = 0.095 - az + rag * 0.6;
			base = band > 0.0 ? swoosh_col : vec3(0.78, 0.9, 0.92);
			edge = abs(band);
		}
		base = mix(base, ink, (1.0 - smoothstep(0.004, 0.013, edge)) * 0.6);
		// played with: chips along its shoulders and nose, dust thrown up its flanks
		float rough = (noise(obj * 6.5 + 2.0) - 0.5) * 1.1 + (noise(obj * 17.0) - 0.5) * 0.6 + (noise(obj * 42.0) - 0.5) * 0.25;
		float w = roof ? -0.46 : -0.5;
		w = max(w, 0.02 - 2.2 * abs(obj.x - 2.15));
		w = max(w, -0.08 - length(vec3(obj.x + 0.85, (obj.y - 0.85) * 1.5, az - 0.66)) * 1.5);
		w = max(w, -0.12 - length(vec3(obj.x - 0.95, (obj.y - 0.65) * 1.5, az - 0.44)) * 1.6);
		float off = w + rough;
		base = mix(base, vec3(0.5, 0.51, 0.54), smoothstep(-0.008, 0.012, off));
		base = mix(base, ink, (1.0 - smoothstep(0.012, 0.04, abs(off))) * 0.45);
		float dust = smoothstep(0.62, 0.36, obj.y + (noise(obj * 5.0) - 0.5) * 0.3);
		base = mix(base, vec3(0.66, 0.54, 0.41), dust * 0.5);
	}
	if (buggy && k == 2 && obj.x < -1.6 && obj.y > 1.28) {  // the wing: its black rubbed grey, scratched along, dust lying in the hollow
		float rub = noise(vec3(obj.x * 9.0, 1.0, obj.z * 2.2)) * 0.6 + noise(obj * 14.0) * 0.4;
		base = mix(base, vec3(0.36, 0.37, 0.41), smoothstep(0.5, 0.62, rub) * 0.6);
		base = mix(base, vec3(0.62, 0.52, 0.41), smoothstep(0.5, 0.78, noise(obj * vec3(5.0, 1.0, 3.0) + 7.0)) * step(0.5, on.y) * 0.5);
		float scratch = noise(vec3(obj.x * 70.0 + obj.z * 6.0, 3.0, obj.z * 2.5));
		base = mix(base, vec3(0.62, 0.63, 0.66), smoothstep(0.8, 0.86, scratch) * 0.7);
		float lip = max(smoothstep(0.02, 0.0, abs(obj.x + 2.2)), smoothstep(0.022, 0.0, abs(obj.x + 1.64)));
		base = mix(base, vec3(0.6, 0.61, 0.64), lip * step(0.42, noise(obj * 11.0)) * 0.8);
	}
	if (buggy && (k == 2 || k == 4) && base.r > 0.5 && base.g < 0.6 && obj.y < 1.34) {  // (its red plastic stays red in the shade)
		own = 0.4;
	}
	if (toy && (k == 2 || k == 4) && base.r > 0.7) {  // (its cream and white plastic stay pale in the shade)
		own = 0.5;
	}
	float bare = 0.0;  // how far this is bare steel
	if (k == 0 && steel) {
		// (the temper line: never the same twice along the blade, its edge breathed on and not drawn)
		float temper = 0.02 * sin(obj.x * 3.1 + 0.5) + 0.03 * (noise(vec3(obj.x * 7.0, 2.0, 5.0)) - 0.5) + 0.016 * (noise(vec3(obj.x * 19.0, 7.0, 1.0)) - 0.5);
		if (on.y < 0.6) {
			float line = 0.43 + 0.075 * smoothstep(1.1, -2.1, obj.x) - 0.3 * smoothstep(2.2, 2.26, obj.x);  // (one clean cut, rising to the tail)
			float below = line - obj.y;
			float lustre = noise(vec3(obj.x * 1.5, obj.y * 90.0, obj.z * 1.5));  // (polished along its length)
			float ham = below - 0.085 - temper;
			vec3 plate = stripe_col * (0.7 + 0.14 * lustre);
			plate = mix(plate, swoosh_col * 0.96, smoothstep(-0.022, 0.012, ham) * (0.9 - 0.35 * smoothstep(0.02, 0.14, ham)));
			bare = smoothstep(-0.003, 0.003, below);
			base = mix(base, plate, bare);
			base = mix(base, ink * 0.7, (1.0 - smoothstep(0.003, 0.009, abs(below))) * 0.9);
			own = bare * 0.6;
		}
		// the lacquer: red under black, and the black worn away where hands would have held it, along the shoulders and
		// over the wheels, with gold dust left round the worn places
		float over = max(exp(-pow((obj.x - 1.35) / 0.62, 2.0)), exp(-pow((obj.x + 1.35) / 0.72, 2.0)));
		float crest = 1.0 - abs(abs(obj.z) - 0.74) / 0.4;
		float rub = noise(obj * vec3(2.2, 9.0, 9.0)) * 0.6 + noise(obj * vec3(6.0, 30.0, 30.0)) * 0.4;  // (rubbed along its length)
		float worn = crest * (0.3 + 0.72 * over) + (rub - 0.5) * 1.7 - 0.42;
		worn = obj.y > 0.68 && obj.y < 1.04 ? worn * smoothstep(0.66, 0.78, obj.y) - 0.3 * (1.0 - smoothstep(0.66, 0.78, obj.y)) : -1.0;
		if (bare < 0.5) {
			float red = smoothstep(-0.012, 0.012, worn);
			base = mix(base, mix(vec3(0.34, 0.05, 0.07), vec3(0.6, 0.085, 0.09), smoothstep(0.0, 0.3, worn)), red);
			own = max(own, red * 0.25);
			vec2 cell = floor(obj.xz / 0.045);
			float pick = hash(vec3(cell, 4.0));
			vec2 q = obj.xz - (cell + 0.5 + 0.5 * (vec2(hash(vec3(cell, 6.0)), hash(vec3(cell, 9.0))) - 0.5)) * 0.045;
			float near = smoothstep(-0.42, -0.02, worn) * (1.0 - smoothstep(0.02, 0.2, worn));
			if (on.y > 0.6 && pick < near * 0.55 && length(q) < 0.005 + 0.008 * hash(vec3(cell, 2.0))) {
				base = vec3(0.9, 0.7, 0.32);
				own = 0.7;
			}
		}
	}
	if (k == 0 && steel && obj.x > 2.25) {  // (the very point: one dark tone, its planes too small to shade)
		base *= 0.6;
		own = 1.0;
	}
	vec3 cast = vec3(0.0);  // the light bar's light on the car itself
	if (wolf) {
		for (int i = 0; i < 2; i++) {
			float lamp = i == 0 ? siren.x : siren.y;
			vec3 hue = i == 0 ? vec3(1.0, 0.13, 0.12) : vec3(0.12, 0.36, 1.0);
			vec3 to = vec3(-0.18, 1.5, i == 0 ? 0.42 : -0.42) - obj;
			cast += hue * lamp * (0.35 + 0.65 * max(0.0, dot(normalize(to), normalize(on)))) / (0.22 + 1.3 * dot(to, to));
			if (k == 5 && obj.y > 1.385 && obj.z * (i == 0 ? 1.0 : -1.0) > 0.0) {
				float clear = step(0.8, base.g) * step(0.8, base.r);
				base = mix(base * mix(0.5, 0.8, clear), mix(hue, vec3(1.0), 0.12 + 0.3 * clear), lamp);
			}
		}
	}
	if (k == 3) {
		ALBEDO = ink;
	} else if (k == 5) {
		ALBEDO = base * (0.94 + 0.1 * grain);
	} else {
		float l = dot(normalize(wn), normalize(sun));
		float lit = smoothstep(0.28, 0.4, l) * 0.55 + smoothstep(0.68, 0.78, l) * 0.45;
		vec3 shade = base * vec3(0.52, 0.54, 0.7);
		vec3 hi = mix(base, vec3(1.0, 0.98, 0.93), k == 4 ? 0.45 : 0.2);
		vec3 c = mix(shade, base, smoothstep(0.0, 0.55, lit));
		c = mix(c, hi, smoothstep(0.62, 1.0, lit));
		float rim = smoothstep(0.03, 0.0, abs(lit - 0.55) - 0.02) * 0.08;  // pigment gathered where one wash meets the next
		c *= 1.0 - rim;
		if (k == 1) {  // glass: what it mirrors, found from where it's seen from and how it's turned: the dark ground, the sky, the sun
			vec3 seen = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
			vec3 bowed = normalize(normalize(wn) + from_mid * 0.42);  // (every pane a little bowed, so the light slides across it)
			vec3 r = reflect(-seen, bowed);
			float brush = (noise(obj * vec3(5.0, 14.0, 14.0)) - 0.5) * 0.05;  // (its edges painted by hand)
			float to_sun = dot(r, normalize(sun)) + brush * 0.5;
			c = mix(base * 0.72, base * 1.2, smoothstep(0.1, 0.22, r.y + brush));
			c = mix(c, vec3(0.42, 0.53, 0.62), smoothstep(0.38, 0.46, to_sun) * 0.3);  // the bright sky round it
			c = mix(c, vec3(0.75, 0.84, 0.9), smoothstep(0.76, 0.8, to_sun) * 0.36);
			c = mix(c, vec3(1.0, 0.99, 0.95), smoothstep(0.981, 0.987, to_sun) * 0.75);  // the sun itself
		}
		c *= 1.0 - smoothstep(0.4, 0.05, abs(dot(NORMAL, VIEW))) * 0.16;  // the wash pools darker at the turn of a surface
		if (k == 0 && lit > 0.8 && !wolf && !toy) {  // dry brush: the paper showing through on the brightest tops
			c = mix(c, paper, smoothstep(0.74, 0.8, noise(obj * vec3(2.5, 16.0, 16.0))) * 0.35);  // (streaks along the car, as a brush runs)
		}
		c *= 0.95 + 0.08 * grain;
		if (lit < 0.3 && !(toy && k == 1)) {  // hatching in the deepest shade
			float h = fract(dot(obj, vec3(9.0, 6.0, 7.0)));
			c = mix(c, ink, smoothstep(0.82, 0.9, h) * 0.3 * (1.0 - lit / 0.3));
		}
		ALBEDO = mix(c, base, own) + cast * (0.35 + 0.65 * base);
	}
}
