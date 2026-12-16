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
enum Mode { WALK, PANEL, DONE, PACK, USB, DOWN }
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
	deck.shuffle()
	base_speed=player.speed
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
		var id=deck[room_index*2+caches.size()]
		var item={"id":id,"grade":rarity(randi_range(0,99)),"state":"Unverified" if id==5 else "Ready"}
		caches.append({"item":item,"pos":point,"open":false,"amount":randi_range(2,5)*5})
		if caches.size()==2:
			break
	return {"enemy":{"pos":center(14,6),"hp":30},"linked":false,"caches":caches,"tier":difficulty,"quiz":QUESTIONS[difficulty].pick_random(),"answers":answers}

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
	prepare_pursuit()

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
		pickup(cache)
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
		pursue(delta)
	queue_redraw()

func _unhandled_key_input(event):
	if Engine.is_editor_hint() or not event.pressed or event.echo:
		return
	handle(event.keycode)

func handle(key):
	if key==KEY_R:
		get_tree().reload_current_scene()
		return
	if mode==Mode.DOWN:
		if key==KEY_E:
			integrity=100
			player.position=center(2,6)
			foe.pos=center(14,6)
			hit_delay=1.5
			mode=Mode.WALK
	elif mode in [Mode.PACK,Mode.USB]:
		kit_input(key)
	elif key==KEY_I and mode==Mode.WALK:
		mode=Mode.PACK
		kit_note=""
	elif mode==Mode.PANEL:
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
	if integrity<=0:
		mode=Mode.DOWN
	if mode!=Mode.WALK:
		player.guarding=false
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
		if mode==Mode.WALK:
			draw_process()
			if hit_delay>1.02:
				draw_rect(Rect2(2,30,476,284),Color("ff4a63"),false,3)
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
	text_at("CYBER DUNGEON",78,18,WHITE,12)
	text_at("0%d    /    %s" % [room_index+1,NAMES[room_index]],240,17,accent,10)
	text_at("%03d SHARDS" % shards,435,17,GOLD,9)
	text_at("HP %d" % integrity,350,14,WHITE,9)
	box(325,18,50,4,"462437")
	box(325,18,integrity*0.5,4,MINT if integrity>35 else "ff5471")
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
	if mode in [Mode.PACK,Mode.USB]:
		inventory()
		msg="Up / Down    Select       E    Use       I    Close" if mode==Mode.PACK else "Choose 1 or 2    /    Esc to go back"
	elif mode!=Mode.WALK:
		box(0,28,480,288,"050918cc")
		box(50,85,380,174,accent)
		box(51,86,378,172,"111c31")
		if mode==Mode.DOWN:
			text_at("SYSTEM OFFLINE",240,148,GOLD,15)
			text_at("E    Recover this room with your equipment",240,183)
			text_at("R    Start a new run",240,207)
			msg="System integrity depleted."
		elif mode==Mode.PANEL:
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
			text_at("Integrity   %d / 100    |    USB   %s" % [integrity,usb_status],240,203,GOLD)
			text_at("R    /    PLAY AGAIN",240,224,GOLD,10)
			msg="Run complete."
	box(0,316,480,22,"121f31")
	text_at(msg,169,331,WHITE,10)
	text_at("LINK ONLINE" if online else "LINK OFFLINE",422,331,MINT if online else GOLD,10)
	text_at("WASD  Move      Left click  Attack      Hold right  Block      E  Use      I  Kit      R  Restart",240,352,"afc2df")

# Phase 3. Each run contains two pieces of each equipment type and two USB scenarios.
const GRADES = ["Common","Uncommon","Rare","Epic","Legendary"]
const TINT = ["e0ebff","78ed9c","67bbff","ce92ff","ffb457"]
const ITEMS = ["Patchblade","Sentinel Sword","Firewall Shield","Vault Shield","Recovery USB","Antivirus USB"]
var deck = [0,1,2,3,4,5]
var pack = []
var cursor := 0
var blade := -1
var shield := -1
var integrity := 100
var usb_status="Pending"
var usb_result := ""
var kit_note := ""
var base_speed := 92.0

func rarity(roll):
	for k in 5:
		if roll < [50,75,90,98,100][k]:
			return k
	return 4

func pickup(cache):
	pack.append(cache.item)
	cursor=pack.size()-1
	kit_note="Chest opened   /   +%d Data Shards" % cache.amount
	mode=Mode.PACK

func activate():
	if pack.is_empty():
		return
	var item=pack[cursor]
	match item.id:
		0,1:
			blade=-1 if blade==cursor else cursor
			player.sword_id=-1 if blade<0 else item.id
			player.edge="c7d6ef" if blade<0 else TINT[item.grade]
			player.queue_redraw()
			player.speed=base_speed+(0 if blade<0 else 6+item.grade*3)
			kit_note="Movement speed   /   %d" % player.speed
		2,3:
			shield=-1 if shield==cursor else cursor
			player.shield_id=-1 if shield<0 else item.id
			player.rim= TINT[item.grade]
			player.queue_redraw()
			kit_note="Shield removed" if shield<0 else "Equipped    /    Hold right click to block towards the cursor"
		4:
			if item.state!="Ready":
				kit_note="Recovery already used."
			elif integrity==100:
				kit_note="Integrity full. Save this drive for later."
			else:
				integrity=min(100,integrity+30+5*item.grade)
				item.state="Used"
				kit_note="Restored from an approved recovery drive."
		5:
			if item.state=="Unverified":
				mode=Mode.USB
			else:
				kit_note=usb_result

func kit_input(key):
	if mode==Mode.USB:
		if key in [KEY_ESCAPE,KEY_I]:
			mode=Mode.PACK
		elif key in [KEY_1,KEY_2]:
			if key==KEY_1:
				pack[cursor].state="Reported"
				usb_result="Reported safely. A label cannot prove origin."
			else:
				var loss=30 if shield<0 else 20-3*pack[shield].grade
				loss=mini(loss,integrity)
				integrity-=loss
				pack[cursor].state="Isolated"
				usb_result="Lost %d integrity. Report unknown devices." % loss
			usb_status=pack[cursor].state
			kit_note=usb_result
			mode=Mode.PACK
		return
	if key in [KEY_ESCAPE,KEY_I]:
		mode=Mode.WALK
	elif key in [KEY_DOWN,KEY_S,KEY_UP,KEY_W] and pack.size()>0:
		cursor=posmod(cursor+(1 if key in [KEY_DOWN,KEY_S] else -1),pack.size())
		kit_note=""
	elif key in [KEY_ENTER,KEY_E,KEY_SPACE]:
		activate()

func icon(id,x,y,c):
	if id<2:
		box(x-2,y-9,4,12,c)
		box(x-1,y-11,2,13,WHITE)
		box(x-5,y+2,10,2,GOLD)
		box(x-1,y+4,2,5,"bc7747")
		box(x-2,y+8,4,2,c)
	elif id<4:
		for i in 4:
			box(x-8+i*2,y-8+i*4,16-i*4,6,c)
		box(x-5,y-6,10,7,"263958")
		box(x-2,y,4,5,"263958")
		box(x-1,y-6,2,11,WHITE)
	else:
		box(x-4,y-10,8,6,WHITE)
		for dx in [-3,1]:
			box(x+dx,y-9,2,2,DARK)
		box(x-6,y-4,12,13,c)
		box(x-4,y-2,8,5,DARK)
		box(x-2,y,4,1,MINT if id==4 else GOLD)

func inventory():
	box(0,28,480,288,"060b18dd")
	box(20,44,440,256,"495d7a")
	box(21,45,438,254,"101c30")
	text_at("F I E L D   K I T",92,68,MINT,13)
	text_at("INTEGRITY    %d / 100" % integrity,369,67,WHITE,10)
	box(36,79,408,1,"384863")
	for i in 6:
		var y=89+i*28
		box(35,y,187,25,"304663" if cursor==i and i<pack.size() else "17263c")
		if i>=pack.size():
			text_at("Empty slot",128,y+16,"8396ac")
			continue
		var entry=pack[i]
		var c=TINT[entry.grade]
		box(35,y,3,25,c)
		icon(entry.id,53,y+12,c)
		text_at(ITEMS[entry.id],114,y+16,WHITE,9)
		text_at("ON" if i in [blade,shield] else GRADES[entry.grade],189,y+16,c,9)
	box(232,89,212,165,"17263c")
	if pack.is_empty():
		text_at("Open a chest to collect gear.",338,174)
	else:
		var item=pack[cursor]
		var c=TINT[item.grade]
		glow(338,114,26,c)
		icon(item.id,338,114,c)
		text_at(ITEMS[item.id],338,145,WHITE,12)
		text_at(GRADES[item.grade].to_upper(),338,160,c)
		var description=[
			["Speed +%d    /    Damage %d" % [6+item.grade*3,15+item.grade*4],"A patch fixes a software flaw."],
			["Speed +%d    /    Damage %d" % [6+item.grade*3,15+item.grade*4],"Monitoring helps spot unusual activity."],
			["Passive defence   /   Hold right to block","A firewall filters network traffic."],
			["Passive defence   /   Hold right to block","Protection cannot verify a USB."],
			["Approved backup   /   "+item.state,"Restore up to %d integrity." % (30+item.grade*5)],
			["Unknown origin   /   "+item.state,"Rarity does not establish trust."]][item.id]
		text_at(description[0],338,184)
		text_at(description[1],338,201,"bed1ee")
		var action="Unequip" if cursor in [blade,shield] else "Equip"
		if item.id>=4:
			action="Restore" if item.id==4 else "Inspect"
		text_at("E    /    "+action,338,233,MINT,11)
	text_at(kit_note,240,281,GOLD,10)
	if mode==Mode.USB:
		box(0,28,480,288,"040812ed")
		box(64,83,352,176,GOLD)
		box(65,84,350,174,"101c30")
		icon(5,240,107,GOLD)
		text_at("UNVERIFIED USB",240,136,GOLD,13)
		text_at("The label says Antivirus. There is no record of its origin.",240,156)
		text_at("How should you handle this device?",240,171)
		for i in 2:
			box(116,184+i*23,248,19,"2a405e")
			text_at(["1    Leave disconnected and report","2    Connect to the archive"][i],240,197+i*23)
		text_at("Esc    Decide later",240,245,"bed1ee")

# Each room owns one corrupted process. Static tiles define both navigation and cover.
var grid = AStarGrid2D.new()
var foe = {}
var hit_delay := 0.0
var stagger := 0.0
var burst := 0.0
var swing_delay := 0.0

func cell(point):
	return Vector2i(floor(point.x/24),floor((point.y-28)/24))

func prepare_pursuit():
	grid.region=Rect2i(0,0,20,12)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for j in layout.size():
		for i in layout[j].length():
			grid.set_point_solid(Vector2i(i,j),layout[j][i] in "#PSCGB")
	foe=states[room_index].enemy
	stagger=0
	burst=0
	hit_delay=1.0
	swing_delay=0
	player.swing=0
	player.guarding=false
	player.flash=0

func clear_path(a,b,radius):
	var count=ceili(a.distance_to(b)/2.0)
	for i in range(count+1):
		var sample=a.lerp(b,float(i)/maxi(count,1))
		for corner in [Vector2.ONE,-Vector2.ONE,Vector2(1,-1),Vector2(-1,1)]:
			if grid.is_point_solid(cell(sample+corner*radius)):
				return false
	return true

func pursue(delta):
	swing_delay=maxf(0,swing_delay-delta)
	player.swing=maxf(0,player.swing-delta)
	player.flash=maxf(0,player.flash-delta)
	hit_delay-=delta
	stagger-=delta
	burst-=delta
	if foe.hp<=0 or stagger>0:
		return
	var target=player.position
	var gap=foe.pos.distance_to(target)
	if gap<=16 and clear_path(foe.pos,target,0):
		if hit_delay<=0:
			if player.guarding and shield>=0 and (gap<1 or player.guard_dir.dot(foe.pos-target)>=gap*0.5):
				hit_delay=1.0
				player.flash=0.22
				stagger=0.32
				notice="Blocked"
				notice_time=0.55
				player.queue_redraw()
				return
			var damage=12 if shield<0 else 8-pack[shield].grade
			integrity=maxi(0,integrity-damage)
			hit_delay=1.25
			if integrity==0:
				mode=Mode.DOWN
				player.guarding=false
				player.visible=false
		return
	# Follow a clear straight line, or turn via safe tile centres around a corner.
	if not clear_path(foe.pos,target,4):
		var route=grid.get_id_path(cell(foe.pos),cell(target))
		if route.size()<2:
			return
		target=center(route[1].x,route[1].y)
		if not clear_path(foe.pos,target,4):
			target=center(route[0].x,route[0].y)
	foe.pos=foe.pos.move_toward(target,delta*(34+room_index*5))

func _unhandled_input(event):
	if Engine.is_editor_hint() or mode!=Mode.WALK:
		return
	if not event is InputEventMouse:
		return
	var point=get_global_transform_with_canvas().affine_inverse()*event.position
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			player.guarding=event.pressed and shield>=0
			if event.pressed and shield<0:
				notice="Equip a shield in your kit first"
				notice_time=1.5
			if player.guarding:
				player.swing=0
			player.queue_redraw()
		elif event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			strike(point)
	if player.guarding:
		player.guard_point=point
		var aim_vector=point-player.position-Vector2(0,-10)
		if aim_vector.length()>1:
			player.guard_dir=aim_vector.normalized()
			player.facing=player.guard_dir
		player.queue_redraw()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not Engine.is_editor_hint() and is_instance_valid(player):
		player.guarding=false

func strike(point):
	if mode!=Mode.WALK or swing_delay>0 or player.guarding:
		return
	var aim=point-(player.position+Vector2(0,-10))
	if aim.length()<1:
		aim=player.facing
	player.aim=aim.normalized()
	player.facing=player.aim
	player.swing=0.22
	swing_delay=0.36
	player.queue_redraw()
	var offset=foe.pos-player.position
	if foe.hp<=0 or offset.length()>39 or not clear_path(player.position,foe.pos,0):
		return
	if offset.length()>10 and player.aim.dot(offset.normalized())<0.34:
		return
	var power=10 if blade<0 else 15+pack[blade].grade*4
	foe.hp=maxi(0,foe.hp-power)
	stagger=0.26
	if foe.hp==0:
		burst=0.38
		notice="Corrupted process quarantined"
		notice_time=2.0

func draw_process():
	var x=foe.pos.x
	var y=foe.pos.y
	if foe.hp<=0:
		if burst>0:
			for i in 10:
				var d=Vector2.from_angle(i*TAU/10)*(0.4-burst)*55
				box(x+d.x,y-9+d.y,2,2,MINT)
		return
	box(x-9,y-3,18,7,"090f2099")
	y+=round(2*sin(t*6))
	glow(x,y-9,23,"ff255d")
	var red="ff486d" if stagger<=0 else WHITE
	for side in [-1,1]:
		box(x+side*9-1,y-16,3,6,red)
		box(x+side*7-1,y-4,3,5,red)
	box(x-9,y-15,18,13,DARK)
	box(x-7,y-18,14,16,DARK)
	box(x-6,y-16,12,12,"9e2254")
	box(x-7,y-13,14,7,red)
	box(x-6,y-12,12,5,"370f36")
	box(x-5,y-11,3,2,"fff096")
	box(x+2,y-11,3,2,"fff096")
	box(x-3,y-5,6,2,red)
	box(x-11,y-24,22,4,DARK)
	box(x-10,y-23,round(20*foe.hp/30.0),2,red)
