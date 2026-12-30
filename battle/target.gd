class_name Target
extends Node3D
## What can be attacked: a part of a giant or a regiment. Orders, missiles and the signs on the screen only ask these questions.


func title() -> String:
	return ""


## What helps against it, for the player.
func advice() -> String:
	return ""


## 1 whole, 0 gone.
func share() -> float:
	return 1.0


func is_broken() -> bool:
	return false


## Nothing covers it.
func is_open() -> bool:
	return true


## Swords and spears can touch it now.
func is_reachable() -> bool:
	return true


func limb_count() -> int:
	return 1


func nearest_limb(_from: Vector2) -> int:
	return 0


## The spot on the ground below a limb, and how wide it is there.
func foot(_limb: int) -> Vector2:
	return Vector2(global_position.x, global_position.z)


func foot_radius() -> float:
	return 0.0


## The middle of one limb, for its ring on the screen.
func heart(_limb: int) -> Vector3:
	return global_position


## Where the ring for one limb floats.
func ring(limb: int) -> Vector3:
	return heart(limb)


## A point on it to shoot at.
func aim(_random: RandomNumberGenerator) -> Vector3:
	return heart(0)


## How many times harm from there counts. high: it comes down from above.
func side(_from: Vector2, _high := false) -> float:
	return 1.0


## Missiles that were aimed at it arrive.
func land(_volley: Shots.Volley) -> void:
	pass
