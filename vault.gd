@tool
extends Node2D

# Each character is a 24-pixel tile. Keep all rows 20 tiles wide.
# # wall, S server, P pillar, C console, G gate, @ spawn
const ARCHIVE = [
	"####################",
	"#..................#",
	"#.SS....P....SS.C..#",
	"#.......P..........#",
	"#...P.......P......#",
	"#...P.......P......#",
	"#..................G",
	"#.@.....P......P...#",
	"#.......P......P...#",
	"#...SS.....SS......#",
	"#..................#",
	"####################"]
const ROOMS = [ARCHIVE, [
	"####################",
	"#..................#",
	"#..P....SS...P..SS.#",
	"#..P.........P.....#",
	"#......P..C.....P..#",
	"#......P........P..#",
	"B..................G",
	"#..SS.....PP.......#",
	"#......P......SS...#",
	"#..P...P...S.......#",
	"#..................#",
	"####################"], [
	"####################",
	"#..................#",
	"#.SS...P....P...SS.#",
	"#......P....P......#",
	"#..P....SS......P..#",
	"#..P............P..#",
	"B..................G",
	"#.....P......P.....#",
	"#.SS..P..P...P..C..#",
	"#........P.........#",
	"#..................#",
	"####################"]]
const NAMES = ["ARCHIVE VAULT","RELAY HALL","CORE GATE"]
const ACCENTS = ["60ffdb","c598ff","65cfff"]
var room_index := 0
var layout = ARCHIVE
var states := []
var walls: StaticBody2D
var shards := 0
var notice := ""
var notice_time := 0.0
var tier := 0
var puzzle := []
var options := []

# The first answer in each record is correct. Shuffle its display position once per room.
const QUESTIONS = [
	[
		["Only managed staff devices may reach the archive.", "Which connection should you restore?", "Managed staff network","Public guest Wi-Fi","Unverified device","Only the managed staff network meets the access rule."],
		["Visitors need internet access only.", "Which network should visitors join?", "Isolated guest Wi-Fi","Staff file network","Admin network","Guest Wi-Fi keeps visitors separate from internal services."]
	],[
		["Sensors send readings to the collector only.", "Which rule gives them the least access they need?", "Allow sensor traffic to collector only","Allow all internal destinations","Block all sensor traffic","Keep the collector reachable without opening other services."],
		["Visitors may print but must stay out of staff systems.", "Which setup meets both requirements?", "Guest access to print service only","Give guests staff network access","Disable printing for guests","Limit guest access to the required printing service."]
	],[
		["An archive is private. Only managed auditors may read it.", "Which rule checks identity, device and access level?", "Auditor AND managed device, read only","Auditor OR managed device, read only","Managed auditors, full access","Require both conditions and withhold write access."],
		["Backups must continue while a faulty sensor is isolated.", "The backup server and sensor share a network. Choose a policy.", "Isolate sensor, retain backup route","Disconnect the entire network","Keep both devices connected as before","Contain the sensor while preserving the required backup path."]
	]]
const DARK = "090f20"
const GOLD = "ffca67"
const MINT = "60ffdb"
const WHITE = "edfaff"
enum Mode { WALK, PANEL, DONE }
var mode = Mode.WALK
var online := false
var feedback := ""
var t := 0.0
@onready var player = $Player

func center(i,j):
	return Vector2(i*24+12,j*24+40)

func find_tile(symbol):
	for j in layout.size():
		var i = layout[j].find(symbol)
		if i>=0:
			return center(i,j)
	return Vector2.ZERO

func _ready():
	if Engine.is_editor_hint():
		return
	enter_room(0,0)

func make_state():
	var roll = randi_range(0,99)
	var limits = [[70,95],[30,80],[10,40]][room_index]
	var difficulty = 0 if roll<limits[0] else (1 if roll<limits[1] else 2)
	var answers = [2,3,4]
	answers.shuffle()
	var spots = []
	for j in range(2,10):
		for i in range(2,18):
			var point = center(i,j)
			if layout[j][i]!="." or j==6 or point.distance_to(player.position)<55:
				continue
			if point.distance_to(find_tile("C"))>75:
				spots.append(point)
	spots.shuffle()
	var caches = []
	for point in spots:
		if not caches.is_empty() and point.distance_to(caches[0].pos)<105:
			continue
		caches.append({"pos":point,"open":false,"amount":randi_range(2,5)*5})
		if caches.size()==2:
			break
	return {"linked":false,"caches":caches,"tier":difficulty,"quiz":QUESTIONS[difficulty].pick_random(),"answers":answers}

func enter_room(index, direction):
	if walls:
		remove_child(walls)
		walls.queue_free()
	room_index=index
	layout=ROOMS[index]
	player.position = find_tile("@") if direction==0 else center(2 if direction>0 else 17,6)
	player.velocity=Vector2.ZERO
	if states.size()<=index:
		states.append(make_state())
	var state=states[index]
	online=state.linked
	tier=state.tier
	puzzle=state.quiz
	options=state.answers
	notice_time=0
	walls = StaticBody2D.new()
	add_child(walls)
	var tile = RectangleShape2D.new()
	tile.size = Vector2(24,24)
	for j in layout.size():
		for i in layout[j].length():
			if layout[j][i] in "#PSCGB":
				var obstacle = CollisionShape2D.new()
				obstacle.position = center(i,j)
				obstacle.shape = tile
				walls.add_child(obstacle)

func nearby_cache():
	if not states.is_empty():
		for cache in states[room_index].caches:
			if not cache.open and player.position.distance_to(cache.pos)<34:
				return cache
	return null

func interact():
	var cache = nearby_cache()
	if cache:
		cache.open=true
		shards+=cache.amount
		notice="+%d Data Shards    /    Cache collected" % cache.amount
		notice_time=2.0
	elif close_to("C") and not online:
		mode=Mode.PANEL
		feedback=""
	elif close_to("G") and online:
		if room_index==ROOMS.size()-1:
			mode=Mode.DONE
		else:
			enter_room(room_index+1,1)
	elif room_index>0 and close_to("B"):
		enter_room(room_index-1,-1)

func close_to(symbol):
	return player.position.distance_to(find_tile(symbol)) < 38

func _physics_process(delta):
	if Engine.is_editor_hint():
		return
	t += delta
	notice_time-=delta
	if mode==Mode.WALK:
		var axis = Input.get_vector("ui_left","ui_right","ui_up","ui_down")
		axis.x += int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A))
		axis.y += int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))
		player.advance(delta,axis)
	queue_redraw()

func _unhandled_key_input(event):
	if Engine.is_editor_hint() or not event.pressed or event.echo:
		return
	handle(event.keycode)

func handle(key):
	if key==KEY_R:
		get_tree().reload_current_scene()
		return
	if mode==Mode.PANEL:
		if key==KEY_ESCAPE:
			mode=Mode.WALK
		elif key in [KEY_1,KEY_2,KEY_3]:
			if options[key-KEY_1]==2:
				online=true
				states[room_index].linked=true
				mode=Mode.WALK
				notice=puzzle[5]
				notice_time=5
			else:
				feedback=puzzle[5]+" Try again."
	elif key==KEY_E and mode==Mode.WALK:
		interact()
	player.visible = mode==Mode.WALK

func box(x,y,w,h,c):
	draw_rect(Rect2(round(x),round(y),w,h),Color(c))

func text_at(message,x,y,c=WHITE,size=9):
	var font = ThemeDB.fallback_font
	var width = font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	draw_string(font,Vector2(round(x-width/2),y),message,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(c))

func glow(x,y,r,c):
	for n in range(1,11):
		draw_circle(Vector2(x,y),r*n/10.0,Color(c,0.035))

func slab(x,y,w,h,top,front):
	box(x,y,w,h,DARK)
	box(x+1,y+1,w-2,h-2,front)
	box(x+1,y+1,w-2,h-6,top)
	box(x+2,y+1,w-4,1,"8190ac")
	box(x+1,y+h-6,w-2,1,"121a31")

func feature(c,x,y):
	if c in ".@":
		return
	box(x+1,y+5,24,22,"080f2177")
	match c:
		"#":
			slab(x,y,24,24,"435273","222943")
			box(x+2,y+3,20,12,"384563")
			box(x+4,y+4,7,1,"536282")
			box(x+16,y+12,3,2,"2b3751")
		"P":
			slab(x,y+12,24,12,"465476","22253e")
			box(x+3,y,18,19,"171f39")
			box(x+5,y,13,18,"505b83")
			for offset in [8,14]:
				box(x+offset,y,2,18,"303956")
			slab(x,y-5,24,16,"60698e","2c3456")
			box(x+4,y-2,16,5,"434d74")
			box(x+9,y+6,6,2,ACCENTS[room_index])
		"S":
			slab(x+1,y-4,22,28,"44587a","18243a")
			for l in 3:
				box(x+3,y+4+l*6,18,5,DARK)
				box(x+5,y+5+l*6,8,2,"324469")
				box(x+17,y+5+l*6,2,2,MINT if sin(t*4+x+l)>0 else "947afa")
			glow(x+12,y+12,32,"614eff")
		"C":
			slab(x,y+8,24,16,"687393","273553")
			box(x+2,y,20,14,DARK)
			box(x+4,y+2,16,10,MINT if online else GOLD)
			text_at(">_",x+12,y+10,DARK,8)
			box(x+5,y+16,14,2,DARK)
			glow(x+12,y+7,28,MINT if online else GOLD)
			if not online:
				for i in 4:
					box(x+8+i,y-10+2*sin(t*4)+i,8-i*2,1,GOLD)
		"B":
			box(x,y,24,24,DARK)
			box(x+21,y,3,24,ACCENTS[room_index])
			text_at("<<",x+10,y+16,ACCENTS[room_index],11)
		"G":
			box(x,y,24,24,DARK)
			for i in 4:
				box(x+4+i*5,y,3,24,"164154" if online else "813849")
			box(x,y,3,24,MINT if online else "ff647b")
			text_at(">>" if online else "X",x+13,y+16,WHITE,11)

func _draw():
	box(0,0,480,360,DARK)
	for j in layout.size():
		for i in layout[j].length():
			var x = i*24
			var y = j*24+28
			var n = (i*157+j*313+i*j*37)%17
			box(x,y,24,24,"161e32")
			box(x+1,y+1,23,23,["27334a","253149","263248","222f46"][n%4])
			box(x+1,y+1,22,1,"34425a")
			box(x+1,y+2,1,21,"303e56")
			box(x+4+n,y+5+n%10,2,1,"414962")
			if n%3==0:
				box(x+7,y+16,5,1,"1b273b")
				box(x+11,y+15,2,1,"1b273b")
	var a=find_tile("C")
	var b=find_tile("G")
	for w in [7,3]:
		var wire = DARK if w==7 else (MINT if online else "976346")
		draw_polyline(PackedVector2Array([a,Vector2(b.x-24,a.y),Vector2(b.x-24,b.y),b]),Color(wire),w)
	for j in layout.size():
		for i in layout[j].length():
			feature(layout[j][i],i*24,j*24+28)
	for x in [36,156,300,444]:
		for y in [43,303]:
			box(x-6,y-6,12,12,DARK)
			box(x-4,y-5,8,9,"d85f34")
			box(x-2,y-6,4,8,GOLD)
			box(x-1,y-3,2,5,"fff3c1")
			glow(x,y,42+3*sin(x+t*6),"ff9945" if room_index==0 else ACCENTS[room_index])
	for i in 28:
		box(30+(i*91)%420,58+fposmod(i*41-t*6,220),1,1,"a7ebff80")
	if not states.is_empty():
		for cache in states[room_index].caches:
			draw_cache(cache)
	hud()

func draw_cache(cache):
	var x=cache.pos.x-10
	var y=cache.pos.y-8
	box(x-2,y+10,24,8,"09101ca0")
	box(x,y+4,20,12,DARK)
	box(x+1,y+6,18,8,"80402c")
	box(x+2,y+12,16,2,"bc6735")
	for offset in [2,16]:
		box(x+offset,y+5,2,10,GOLD if not cache.open else "926a4b")
	if cache.open:
		box(x,y-5,20,10,DARK)
		box(x+1,y-4,18,7,"794230")
		box(x+3,y-2,14,5,"43243b")
		box(x+1,y+4,18,3,"161524")
	else:
		glow(x+10,y+6,21,"ffaf32")
		box(x,y-1,20,9,DARK)
		box(x+1,y,18,6,"d67830")
		box(x+2,y,16,2,"ffe195")
		box(x+1,y+5,18,2,GOLD)
		box(x+7,y+4,6,7,DARK)
		box(x+8,y+5,4,5,GOLD)
		box(x+9,y+6,2,3,DARK)
		var sy=y-6+sin(4*t+x)*2
		box(x+9,sy-2,1,5,WHITE)
		box(x+7,sy,5,1,WHITE)

func hud():
	var accent=ACCENTS[room_index]
	box(0,0,480,28,DARK)
	box(0,316,480,44,DARK)
	box(10,9,8,8,accent)
	box(12,11,4,4,DARK)
	text_at("R E L A Y   K E E P",76,18,WHITE,12)
	text_at("0%d    /    %s" % [room_index+1,NAMES[room_index]],240,17,accent,10)
	text_at("%03d   SHARDS" % shards,420,17,GOLD,10)
	var msg=["Find the amber console in the upper right.","Find the amber console near the centre.","Find the amber console in the lower right."][room_index]
	if online:
		msg="Follow the green cable to the east gate."
	if is_instance_valid(player):
		if nearby_cache():
			msg="E    Open supply chest"
		elif close_to("G"):
			msg="Gate locked. Restore the link at the console."
			if online:
				msg="E    Finish run" if room_index==2 else "E    Enter "+NAMES[room_index+1]
		elif room_index>0 and close_to("B"):
			msg="E    Return to "+NAMES[room_index-1]
		elif close_to("C") and not online:
			msg="E    Inspect network console"
		elif notice_time>0:
			msg=notice
	if mode!=Mode.WALK:
		box(0,28,480,288,"050918cc")
		box(50,85,380,174,accent)
		box(51,86,378,172,"111c31")
		if mode==Mode.PANEL:
			text_at("NETWORK ACCESS    /    "+["EASY","MEDIUM","HARD"][tier],240,108,accent,12)
			text_at(puzzle[0],240,129)
			text_at(puzzle[1],240,143)
			for i in 3:
				box(95,151+i*22,290,19,"223651")
				text_at("%d     %s" % [i+1,puzzle[options[i]]],240,164+i*22)
			text_at(feedback if feedback else "Choose a policy using 1, 2 or 3.",240,237,GOLD)
			msg="Esc    Close console"
		else:
			text_at("ARCHIVE SECURED",240,129,MINT,17)
			text_at("3 / 3 links restored    •    %d Data Shards" % shards,240,162,WHITE,11)
			var found=0
			for state in states:
				for cache in state.caches:
					if cache.open:
						found+=1
			text_at("%d / 6 supply chests recovered" % found,240,185)
			text_at("R    /    PLAY AGAIN",240,224,GOLD,10)
			msg="Run complete."
	box(0,316,480,22,"121f31")
	text_at(msg,169,331,WHITE,10)
	text_at("LINK ONLINE" if online else "LINK OFFLINE",422,331,MINT if online else GOLD,10)
	text_at("WASD  /  Arrows     Move                  E     Interact                  R     Restart",240,352,"afc2df")
