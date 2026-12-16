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
	if guarding:
		var aim_vector=guard_point-position-Vector2(0,-10)
		if aim_vector.length()>1:
			guard_dir=aim_vector.normalized()
		facing=guard_dir
	elif direction != Vector2.ZERO:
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
	paint_sword()
	if shield_id>=0:
		paint_shield()

var swing := 0.0
var aim := Vector2.RIGHT
var sword_id := -1
var edge := "c7d6ef"

func paint_sword():
	var side=1 if (aim.x if swing>0 else facing.x)>=0 else -1
	if guarding:
		side=-side
	var angle=-0.85 if side==1 else PI+0.85
	var hand=Vector2(side*8,-8)
	if swing>0:
		var progress=1-swing/0.22
		angle=aim.angle()+lerp(-1.25,1.25,progress)
		hand=Vector2(0,-10)+Vector2.from_angle(angle)*8
		draw_set_transform(Vector2(0,-10))
		draw_arc(Vector2.ZERO,29,angle-0.85,angle,14,Color(edge,0.65),2)
		draw_arc(Vector2.ZERO,25,angle-0.6,angle,10,Color(1,1,1,0.55),1)
	draw_set_transform(hand,angle)
	var tip=18 if sword_id<0 else 21
	block(-3,-2,tip+4,5,"090f20")
	block(-3,-1,7,3,"b97441")
	block(2,-5,3,11,"090f20")
	block(3,-4,1,9,"ffcf60")
	block(5,-1,tip-5,3,edge)
	block(5,-1,tip-5,1,"ffffff")
	block(tip,0,2,1,edge)
	if sword_id>=0:
		block(6,0,tip-8,1,"30f6da" if sword_id==0 else "a269fc")
		block(2,-1,3,3,edge)

var shield_id := -1
var rim := "ffffff"
var guarding := false
var guard_dir := Vector2.RIGHT
var guard_point := Vector2.ZERO
var flash := 0.0

func paint_shield():
	var offset=Vector2(-8 if facing.x>=0 else 8,-6)
	var accent="64ffda" if shield_id==2 else "ffcd64"
	if guarding:
		var middle=Vector2(0,-10)
		var angle=guard_dir.angle()
		draw_set_transform(middle)
		draw_arc(Vector2.ZERO,18,angle-PI/3,angle+PI/3,22,Color(accent,0.35),3)
		draw_arc(Vector2.ZERO,19,angle-PI/3,angle+PI/3,22,Color.WHITE if flash>0 else Color(accent),1)
		offset=middle+guard_dir*11
	draw_set_transform(offset.round())
	var border="ffffff" if flash>0 else rim
	for i in 4:
		block(-6+i,-6+i*3,12-i*2,5,"080f21")
		block(-5+i,-5+i*3,10-i*2,3,border)
	block(-4,-4,8,6,"223858")
	block(-3,2,6,2,"223858")
	block(-2,4,4,1,"223858")
	if shield_id==2:
		block(-3,-2,6,1,accent)
		block(-1,-4,2,7,accent)
	else:
		block(-2,-3,4,4,accent)
		block(-1,1,2,2,accent)
		block(-1,-2,2,2,"15213f")
