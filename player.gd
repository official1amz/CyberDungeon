@tool
extends CharacterBody2D

@export var speed := 92.0
var stride := 0.0
var facing := Vector2.RIGHT
var walking := false

func _ready():
	if Engine.is_editor_hint():
		return
	motion_mode = MOTION_MODE_FLOATING
	var feet := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12,8)
	feet.shape = shape
	add_child(feet)

func advance(delta: float, direction: Vector2):
	velocity = direction.normalized() * speed
	move_and_slide()
	walking = get_position_delta().length() > 0.01
	if direction != Vector2.ZERO:
		facing = direction
	if walking:
		stride += delta * 12
	queue_redraw()

func block(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func _draw():
	var s = round(sin(stride)*2) if walking else 0
	var dark = "090f20"
	block(-9,-3,18,7,"0d1426aa")
	draw_set_transform(Vector2.ZERO,0,Vector2(-1 if facing.x<0 else 1,1))
	for i in [-1,1]:
		block(i*4-3,-5+i*s,6,8,dark)
		block(i*4-2,-4+i*s,4,5,"596787")
	draw_set_transform(Vector2(0,-1 if s else 0),0,Vector2(-1 if facing.x<0 else 1,1))
	block(-7,-13,14,11,dark)
	block(-5,-12,10,8,"328e99")
	block(-4,-10,8,4,"58d6cf")
	for x in [-9,5]:
		block(x,-12,4,8,dark)
		block(x+1,-10,3,4,"ffca67")
	block(-8,-21,16,10,dark)
	block(-6,-24,12,14,dark)
	block(-6,-20,12,9,"91b3ce")
	block(-5,-22,10,4,"edfaff")
	if facing.x==0 and facing.y<0:
		block(-4,-17,8,3,"405075")
	else:
		var a = -6 if facing.x==0 else -3
		block(a,-19,11,6,dark)
		block(a+2,-18,8,3,"60ffdb")
		block(a+6,-18,3,1,"ffffff")
	block(-6,-12,12,3,"ff9653")
	block(-7,-12,9,1,"ffca67")
	block(-9,-11,4,6,"e76846")
