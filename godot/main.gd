extends Node2D
const W = 25
const H = 19
const TILE = 28
const SAVE = "user://expedition.json"
var rng = RandomNumberGenerator.new()
var tiles = {}
var seen = {}
var enemies = {}
var loot = {}
var hero = Vector2i(2,2)
var exit_pos = Vector2i(2,2)
var stairs = Vector2i(22,16)
var floor_no = 1
var hp = 30
var level = 1
var xp = 0
var gold = 0
var pending = 0
var weapon = 5
var scroll = 1
var base = true
var message = "Добро пожаловать"
var font = ThemeDB.fallback_font
func _ready():
	rng.randomize()
	setup_controls()
	load_game()
	queue_redraw()
func save_game():
	var f = FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"level":level,"xp":xp,"gold":gold,"weapon":weapon}))
func load_game():
	if not FileAccess.file_exists(SAVE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if d is Dictionary:
		level = int(d.get("level",1))
		xp = int(d.get("xp",0))
		gold = int(d.get("gold",0))
		weapon = int(d.get("weapon",5))
	hp = max_hp()
func max_hp():
	return 30 + (level-1)*5
func carve(p:Vector2i):
	if p.x>0 and p.x<W-1 and p.y>0 and p.y<H-1: tiles[p]=true
func generate():
	tiles.clear(); seen.clear(); enemies.clear(); loot.clear()
	var last = exit_pos
	for i in range(8):
		var c = Vector2i(rng.randi_range(3,W-4),rng.randi_range(3,H-4))
		if i==7: c=stairs
		for x in range(c.x-2,c.x+3):
			for y in range(c.y-2,c.y+3): carve(Vector2i(x,y))
		while last.x != c.x:
			last.x += signi(c.x-last.x); carve(last)
		while last.y != c.y:
			last.y += signi(c.y-last.y); carve(last)
	carve(exit_pos)
	hero=exit_pos
	var cells=tiles.keys(); cells.shuffle()
	for p in cells:
		if p.distance_to(hero)<5 or p==stairs: continue
		if enemies.size()<5+floor_no*2:
			enemies[p]={"hp":6+level*2+floor_no*3,"damage":1+level+floor_no,"kind":rng.randi_range(0,1)}
		elif loot.size()<6: loot[p]=rng.randi_range(3,9)*floor_no
	update_seen()
func visible(p:Vector2i):
	if hero.distance_to(p)>5: return false
	var n=maxi(absi(p.x-hero.x),absi(p.y-hero.y))
	for i in range(1,n):
		var q=Vector2i(Vector2(hero).lerp(Vector2(p),float(i)/n).round())
		if not tiles.has(q): return false
	return true
func update_seen():
	for p in tiles:
		if visible(p): seen[p]=true
func start_run():
	base=false; floor_no=1; pending=0; scroll=1; hp=max_hp(); generate(); message="Вылазка началась"
func return_base(success:bool):
	if success: gold+=pending
	message="Добыча сохранена: %d"%pending if success else "Гибель: добыча потеряна"
	pending=0; base=true; hp=max_hp(); save_game()
func step(d:Vector2i):
	var p=hero+d
	if not tiles.has(p): return
	if d.x!=0 and d.y!=0 and not tiles.has(hero+Vector2i(d.x,0)) and not tiles.has(hero+Vector2i(0,d.y)): return
	if enemies.has(p):
		enemies[p].hp-=weapon
		if enemies[p].hp<=0:
			enemies.erase(p); pending+=3*floor_no; xp+=2
			if xp>=level*6: xp-=level*6; level+=1
			save_game()
	else:
		hero=p
		if loot.has(p): pending+=loot[p]; loot.erase(p)
	turn()
func turn():
	for p in enemies.keys():
		if not enemies.has(p): continue
		var e=enemies[p]
		var dist=hero.distance_to(p)
		if dist<=1.5 or (e.kind==1 and dist<=4 and visible(p)):
			hp-=e.damage
		elif dist<=7:
			var delta=hero-p
			var q=p+Vector2i(signi(delta.x),signi(delta.y))
			if tiles.has(q) and not enemies.has(q) and q!=hero:
				enemies.erase(p); enemies[q]=e
		if hp<=0: return_base(false); return
	update_seen()
func _unhandled_key_input(event):
	if not event.pressed or event.echo: return
	act(event.keycode)
func act(k):
	if base:
		if k==KEY_ENTER: start_run()
		if k==KEY_U and gold>=10:
			gold-=10; weapon+=1; save_game(); message="Оружие улучшено"
	else:
		var dirs={KEY_W:Vector2i(0,-1),KEY_S:Vector2i(0,1),KEY_A:Vector2i(-1,0),KEY_D:Vector2i(1,0),KEY_Q:Vector2i(-1,-1),KEY_E:Vector2i(1,-1),KEY_Z:Vector2i(-1,1),KEY_C:Vector2i(1,1),KEY_UP:Vector2i(0,-1),KEY_DOWN:Vector2i(0,1),KEY_LEFT:Vector2i(-1,0),KEY_RIGHT:Vector2i(1,0)}
		if dirs.has(k): step(dirs[k])
		elif k==KEY_R and scroll>0: scroll-=1; return_base(true)
		elif k==KEY_SPACE: turn()
		elif k==KEY_ENTER:
			if hero==exit_pos: return_base(true)
			elif hero==stairs:
				if floor_no==3: return_base(true)
				else: floor_no+=1; generate()
	queue_redraw()
func label_at(p:Vector2,s:String,size:int=18):
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("e8dfc9"))
func cell(p:Vector2i,c:Color):
	draw_rect(Rect2(Vector2(p)*TILE+Vector2(2,2),Vector2(TILE-3,TILE-3)),c)
func _draw():
	draw_rect(Rect2(0,0,960,640),Color("171c24"))
	if base:
		label_at(Vector2(40,65),"ПОСЕЛЕНИЕ",32)
		label_at(Vector2(40,115),"Enter — новая вылазка")
		label_at(Vector2(40,150),"U — улучшить оружие (10 золота)")
	else:
		for p in seen:
			cell(p,Color("555747") if visible(p) else Color("292e32"))
		for p in [exit_pos,stairs]:
			if seen.has(p): cell(p,Color("427b77"))
		for p in loot:
			if visible(p): cell(p,Color("c7a44a"))
		for p in enemies:
			if visible(p): cell(p,Color("ae5050") if enemies[p].kind==0 else Color("a46db0"))
		cell(hero,Color("eee0a3"))
	label_at(Vector2(715,45),"Уровень %d"%level)
	label_at(Vector2(715,75),"HP %d / %d"%[hp,max_hp()])
	label_at(Vector2(715,105),"Урон %d"%weapon)
	label_at(Vector2(715,135),"Золото %d"%gold)
	label_at(Vector2(715,165),"Добыча %d"%pending)
	label_at(Vector2(715,195),"Этаж %d"%floor_no)
	label_at(Vector2(715,225),"Свиток %d"%scroll)
	label_at(Vector2(715,280),"WASD / QEZC",16)
	label_at(Vector2(715,305),"R — эвакуация",16)
	label_at(Vector2(715,330),"Enter — лестница",16)
	label_at(Vector2(715,355),"Space — ждать",16)
	label_at(Vector2(20,580),message,22)

func setup_controls():
	var controls = [["↖",KEY_Q,725,380],["↑",KEY_W,795,380],["↗",KEY_E,865,380],["←",KEY_A,725,435],["Ждать",KEY_SPACE,795,435],["→",KEY_D,865,435],["↙",KEY_Z,725,490],["↓",KEY_S,795,490],["↘",KEY_C,865,490],["Вход / выход",KEY_ENTER,20,600],["Эвакуация",KEY_R,220,600],["Улучшить",KEY_U,420,600]]
	for c in controls:
		var b = Button.new()
		b.text = c[0]
		b.position = Vector2(c[2],c[3])
		b.size = Vector2(65,50) if c[2]>=725 else Vector2(185,38)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(act.bind(c[1]))
		add_child(b)
