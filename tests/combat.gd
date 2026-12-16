extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var r=load("res://Vault.tscn").instantiate()
	root.add_child(r)
	current_scene=r
	r.set_physics_process(false)
	await physics_frame
	var p=r.player
	var targets=0
	for n in 3:
		r.enter_room(n,1)
		for y in range(1,11):
			for x in range(1,19):
				if r.layout[y][x] not in ".@": continue
				p.position=r.center(x,y)
				r.foe.pos=r.center(14,6)
				r.hit_delay=0
				r.integrity=100
				for tick in 450:
					r.pursue(0.05)
					if r.integrity<100: break
				assert(r.integrity==88,"path failed "+str([n,x,y,r.foe.pos]))
				targets+=1
		p.position=r.center(7,6)
		r.foe.pos=p.position+Vector2(26,0)
		r.handle(KEY_I)
		r.strike(r.foe.pos)
		assert(r.foe.hp==30)
		r.handle(KEY_I)
		r.strike(p.position-Vector2(25,10))
		assert(r.foe.hp==30)
		for i in 3:
			r.swing_delay=0
			var click=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=true
			click.position=r.foe.pos-Vector2(0,10)
			root.push_input(click,true)
			root.push_input(click,true)
			assert(r.foe.hp==20-10*i)
		r.pursue(1)
		assert(r.integrity==88)
	r.enter_room(0,-1)
	assert(r.foe.hp==0)
	r.foe.hp=30
	r.foe.pos=p.position
	r.integrity=1
	r.pursue(1.1)
	assert(r.mode==r.Mode.DOWN)
	r.handle(KEY_E)
	assert(r.mode==r.Mode.WALK and r.integrity==100)
	r.foe.pos=p.position+Vector2(15,0)
	var right=InputEventMouseButton.new()
	right.button_index=MOUSE_BUTTON_RIGHT
	right.position=p.position+Vector2(60,-10)
	right.pressed=true
	root.push_input(right,true)
	assert(not p.guarding)
	r.pack=[{"id":2,"grade":2},{"id":3,"grade":1}]
	r.activate()
	assert(p.shield_id==2)
	root.push_input(right,true)
	assert(p.guarding)
	r.hit_delay=0
	r.pursue(0.01)
	assert(r.integrity==100 and p.flash>0)
	r.strike(right.position)
	assert(r.foe.hp==30)
	r.foe.pos=p.position-Vector2(15,0)
	r.pursue(1.3)
	assert(r.integrity==94)
	right.position=p.position-Vector2(60,10)
	root.push_input(right,true)
	r.pursue(1.3)
	assert(r.integrity==94)
	right.pressed=false
	root.push_input(right,true)
	r.pursue(1.3)
	assert(not p.guarding and r.integrity==88)
	right.pressed=true
	root.push_input(right,true)
	r.handle(KEY_I)
	assert(not p.guarding)
	r.cursor=1
	r.handle(KEY_E)
	assert(p.shield_id==3)
	r.handle(KEY_E)
	assert(p.shield_id==-1)
	print("SHIELD PASS")
	print("COMBAT PASS ",targets)
	quit()
