extends RefCounted
## A part of a giant and a regiment are the same thing for whoever attacks them.

func test_a_regiment_and_a_part_answer_the_same_questions(t) -> void:
	var b: Battle = t.battle()
	var part: Target = b.boss.part(&"DIAL")
	var men: Target = b.regiments[0]
	t.check(part.title() == b.boss.part(&"DIAL").def.title and part.title() != "", "the part has no title")
	t.check(men.title() == "Spear guard" and men.share() == 1.0 and men.is_open() and not men.is_broken(), "a fresh regiment is no target")
	t.check(men.foot(0).distance_to(b.regiments[0].middle) < 0.01, "it stands somewhere else")
	b.regiments[0].spirit.leadership = 0.0
	b.begin()
	b.tick(1.0 / 30.0)
	t.check(men.is_broken() and not men.is_open(), "one that runs still counts as whole")
	t.check(b.targets().size() == b.boss.parts.size(), "the parts are not the targets")
