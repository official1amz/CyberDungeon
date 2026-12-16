extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var room=load("res://Vault.tscn").instantiate()
	root.add_child(room)
	current_scene=room
	room.set_physics_process(false)
	await physics_frame
	var p=room.player
	var variants={}
	var counts=[0,0,0,0,0]
	for roll in 100: counts[room.rarity(roll)]+=1
	assert(counts==[50,25,15,8,2])
	for run_id in 50:
		var total=0
		for n in 3:
			assert(room.room_index==n and not room.online)
			var state=room.states[n]
			variants[str(n)+str(room.tier)]=true
			var reachable={}
			var queue=[room.center(2,6)]
			while queue.size():
				var pos=queue.pop_back()
				if reachable.has(pos): continue
				reachable[pos]=true
				for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					var next=pos+d*24
					if room.layout[int((next.y-28)/24)][int(next.x/24)] in ".@":
						queue.append(next)
			assert(state.caches.size()==2)
			assert(reachable.has(p.position))
			assert(reachable.has(room.center(18,6)))
			for c in state.caches:
				assert(reachable.has(c.pos))
				p.position=c.pos
				room.handle(KEY_E)
				assert(room.mode==room.Mode.PACK)
				room.handle(KEY_I)
				total+=c.amount
				room.handle(KEY_E)
				assert(room.shards==total and c.open)
			p.position=room.find_tile("C")+Vector2.DOWN*24
			assert(reachable.has(p.position))
			room.handle(KEY_E)
			assert(room.mode==1)
			if run_id==0: await process_frame
			for i in [3,4]:
				room.handle(KEY_1+room.options.find(i))
				assert(not room.online and room.feedback!="")
			room.handle(KEY_1+room.options.find(2))
			assert(room.online and p.visible)
			if n>0:
				p.position=room.center(1,6)
				room.handle(KEY_E)
				assert(room.room_index==n-1 and room.online and room.states[n-1].caches[0].open)
				p.position=room.center(18,6)
				room.handle(KEY_E)
				assert(room.states[n]==state and room.online)
			p.position=room.center(18,6)
			if n==2:
				assert(room.pack.size()==6)
				room.handle(KEY_I)
				var ids=room.pack.map(func(x): return x.id)
				for id in [0,1,2,3]:
					room.cursor=ids.find(id)
					room.handle(KEY_E)
					if id<2: assert(room.blade==room.cursor and p.speed>92)
					else: assert(room.shield==room.cursor)
				if run_id%3==0: room.handle(KEY_E)
				room.cursor=ids.find(5)
				room.handle(KEY_E)
				assert(room.mode==room.Mode.USB)
				room.handle(KEY_ESCAPE)
				room.handle(KEY_E)
				room.handle(KEY_1 if run_id%2==0 else KEY_2)
				var health=room.integrity
				if run_id%2==0: assert(health==100)
				elif room.shield<0: assert(health==70)
				else: assert(health>70 and health<100)
				room.handle(KEY_E)
				assert(room.integrity==health and room.mode==room.Mode.PACK)
				room.cursor=ids.find(4)
				room.handle(KEY_E)
				assert(room.integrity==100)
				room.handle(KEY_I)
			room.handle(KEY_E)
		assert(room.mode==2 and total==room.shards)
		if run_id==0: await process_frame
		room.handle(KEY_R)
		await scene_changed
		room=current_scene
		room.set_physics_process(false)
		p=room.player
		assert(room.pack.is_empty() and room.shards==0 and room.room_index==0)
	print("PASS 50 runs ",variants)
	quit()
