@tool
extends Node2D

# Each character is a 24-pixel tile. Keep all rows 20 tiles wide.
# # wall, S server, P pillar, C console, G gate, @ spawn
const ROOM = [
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
	for j in ROOM.size():
		var i = ROOM[j].find(symbol)
		if i>=0:
			return center(i,j)
	return Vector2.ZERO

func _ready():
	if Engine.is_editor_hint():
		return
	player.position = find_tile("@")
	var walls = StaticBody2D.new()
	add_child(walls)
	var tile = RectangleShape2D.new()
	tile.size = Vector2(24,24)
	for j in ROOM.size():
		for i in ROOM[j].length():
			if ROOM[j][i] in "#PSCG":
				var obstacle = CollisionShape2D.new()
				obstacle.position = center(i,j)
				obstacle.shape = tile
				walls.add_child(obstacle)

func close_to(symbol):
	return player.position.distance_to(find_tile(symbol)) < 38

func _physics_process(delta):
	if Engine.is_editor_hint():
		return
	t += delta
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
		match key:
			KEY_ESCAPE: mode=Mode.WALK
			KEY_1:
				online=true
				mode=Mode.WALK
			KEY_2: feedback="Keep the guest network separate. Try again."
			KEY_3: feedback="The device has no verified identity. Try again."
	elif key==KEY_E and mode==Mode.WALK:
		if close_to("C") and not online:
			mode=Mode.PANEL
			feedback=""
		elif close_to("G") and online:
			mode=Mode.DONE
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
			box(x+9,y+6,6,2,"bc92ff")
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
		"G":
			box(x,y,24,24,DARK)
			for i in 4:
				box(x+4+i*5,y,3,24,"164154" if online else "813849")
			box(x,y,3,24,MINT if online else "ff647b")
			text_at(">>" if online else "X",x+13,y+16,WHITE,11)

func _draw():
	box(0,0,480,360,DARK)
	for j in ROOM.size():
		for i in ROOM[j].length():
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
	for j in ROOM.size():
		for i in ROOM[j].length():
			feature(ROOM[j][i],i*24,j*24+28)
	for x in [36,156,300,444]:
		for y in [43,303]:
			box(x-6,y-6,12,12,DARK)
			box(x-4,y-5,8,9,"d85f34")
			box(x-2,y-6,4,8,GOLD)
			box(x-1,y-3,2,5,"fff3c1")
			glow(x,y,42+3*sin(x+t*6),"ff9945")
	for i in 28:
		box(30+(i*91)%420,58+fposmod(i*41-t*6,220),1,1,"a7ebff80")
	hud()

func hud():
	box(0,0,480,28,DARK)
	box(0,316,480,44,DARK)
	box(10,9,8,8,MINT)
	box(12,11,4,4,DARK)
	text_at("R E L A Y   K E E P",76,18,WHITE,12)
	text_at("01    /    ARCHIVE VAULT",406,17,MINT,10)
	var msg="Find the amber console in the upper right."
	if online:
		msg="Follow the green cable to the east gate."
	if is_instance_valid(player):
		if close_to("G"):
			msg="E    Enter the archive" if online else "Gate locked. Restore the link at the console."
		elif close_to("C") and not online:
			msg="E    Inspect network console"
	if mode!=Mode.WALK:
		box(0,28,480,288,"050918cc")
		box(60,93,360,158,MINT)
		box(61,94,358,156,"111c31")
		if mode==Mode.PANEL:
			text_at("ARCHIVE   /   LINK RECOVERY",240,116,MINT,12)
			text_at("Only managed staff devices may reach the archive.",240,136)
			text_at("Which connection should you restore?",240,149)
			var choices=["1    Managed staff network","2    Public guest Wi-Fi","3    Unverified device"]
			for i in 3:
				box(137,159+i*19,206,16,"223651")
				text_at(choices[i],240,170+i*19)
			text_at(feedback if feedback else "Select a link using 1, 2 or 3.",240,232,GOLD)
			msg="Esc    Close console"
		else:
			text_at("ARCHIVE ONLINE",240,139,MINT,17)
			text_at("Staff access restored. Guest devices remain isolated.",240,170)
			text_at("Network segmentation helps limit access between groups.",240,186)
			text_at("R    /    PLAY AGAIN",240,224,GOLD,10)
			msg="Room complete."
	box(0,316,480,22,"121f31")
	text_at(msg,169,331,WHITE,10)
	text_at("LINK ONLINE" if online else "LINK OFFLINE",422,331,MINT if online else GOLD,10)
	text_at("WASD  /  Arrows     Move                  E     Interact                  R     Restart",240,352,"afc2df")
