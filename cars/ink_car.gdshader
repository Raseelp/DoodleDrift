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
uniform vec3 stripe_col = vec3(1.0);
uniform vec3 swoosh_col = vec3(1.0, 0.4, 0.3);

varying vec3 obj;
varying vec3 wn;
varying vec3 on;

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

void vertex() {
	obj = VERTEX;
	on = NORMAL;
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
		if (k == 1) {  // glass: dark, nearly even, the sky's light in a slanted streak
			c = mix(base * 0.8, base * 1.15, lit);
			float s = fract((obj.x * 0.8 + obj.y * 1.4 + obj.z * 0.3) * 1.3);
			c = mix(c, vec3(0.9, 0.94, 0.97), smoothstep(0.06, 0.0, abs(s - 0.3)) * 0.35);
		}
		c *= 1.0 - smoothstep(0.4, 0.05, abs(dot(NORMAL, VIEW))) * 0.16;  // the wash pools darker at the turn of a surface
		if (k == 0 && lit > 0.8) {  // dry brush: the paper showing through on the brightest tops
			c = mix(c, paper, smoothstep(0.74, 0.8, noise(obj * vec3(2.5, 16.0, 16.0))) * 0.35);  // (streaks along the car, as a brush runs)
		}
		c *= 0.95 + 0.08 * grain;
		if (lit < 0.3) {  // hatching in the deepest shade
			float h = fract(dot(obj, vec3(9.0, 6.0, 7.0)));
			c = mix(c, ink, smoothstep(0.82, 0.9, h) * 0.3 * (1.0 - lit / 0.3));
		}
		ALBEDO = c;
	}
}
