// Reads one soldier from the data picture (written by regiments/soldiers.gd) and works out where he is now.
uniform sampler2D soldiers : filter_nearest, repeat_disable;
uniform float speed = 4.5;

struct Soldier { vec2 at; vec2 face; float up; float turn; float moving; float mode; float seed; float since; };

Soldier soldier(int i) {
	vec4 a = texelFetch(soldiers, ivec2(0, i), 0), b = texelFetch(soldiers, ivec2(1, i), 0), c = texelFetch(soldiers, ivec2(2, i), 0);
	Soldier s;
	float long = b.y - b.x, t = long <= 0.0 ? 1.0 : clamp((battle_time - b.x) / long, 0.0, 1.0);
	s.at = mix(a.xy, a.zw, t);
	s.mode = b.z; s.seed = b.w; s.since = battle_time - b.y;
	s.moving = s.mode < 0.5 && t < 1.0 && distance(a.xy, a.zw) > 0.25 ? 1.0 : 0.0;
	s.face = s.moving > 0.5 ? normalize(a.zw - a.xy) : c.xy;
	s.up = s.mode > 0.5 ? 13.0 * long * long * t * (1.0 - t) : 0.0; // thrown: up and down again under gravity
	s.turn = s.mode > 0.5 ? (t < 1.0 ? c.z * (battle_time - b.x) : (s.seed > 0.5 ? 1.5 : -1.5)) : 0.0;
	if (s.mode > 2.5) s.up = -90.0; // he has left the field
	return s;
}
