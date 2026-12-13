extends Control

const Sim = preload("res://scripts/match.gd")
const CREAM = Color("fff3dc")
const GOLD = Color("ffbe51")
const CYAN = Color("55e4eb")
const RED = Color("ff6953")
const INK = Color("101b20")
const DIM = Color("bfc8c9")
const PLATE = Color("0d191ff0")
var w
var bold = SystemFont.new()
var normal = SystemFont.new()
var buttons = {}
var grad = GradientTexture2D.new()

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bold.font_names=["Bahnschrift","Arial"]
	bold.font_weight=750
	normal.font_names=["Segoe UI","Arial"]
	normal.font_weight=500
	grad.gradient=Gradient.new()
	grad.gradient.colors=PackedColorArray([Color("08151bf9"),Color("08151bdf"),Color("08151b00")])
	grad.gradient.offsets=PackedFloat32Array([0,.52,1])

func box(x,y,a,b,c): draw_rect(Rect2(x,y,a,b),c)

func txt(v,x,y,s=20,c=CREAM,align=0,heavy=false,shadow=false):
	var font=bold if heavy else normal
	var t=str(v)
	var pos=Vector2(x,y)
	if align: pos.x-=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x*align*.5
	if shadow: draw_string_outline(font,pos,t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,5,Color("071218ca"))
	draw_string(font,pos,t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,c)

func pick(p):
	for key in buttons:
		if buttons[key].has_point(p): return key
	return ""

func button(key,label,x,y,a,h,primary=false):
	var r=Rect2(x,y,a,h)
	buttons[key]=r
	var over=r.has_point(get_local_mouse_position())
	var bg=(Color("ffd785") if over else GOLD) if primary else (Color("42535b") if over else Color("273740ef"))
	draw_rect(r,bg)
	txt(label,x+a/2.,y+h*.5+7,21 if primary else 18,INK if primary else CREAM,1,true)

func _draw():
	buttons.clear()
	if not w or w.state=="load":
		box(0,0,1440,810,INK)
		txt("Т А Н Ч И К И",720,401,43,CREAM,1,true)
		txt("ЯНТАРНАЯ ДОЛИНА    /    ЗАГРУЗКА",720,449,17,GOLD,1,true)
		return
	if w.state=="menu": title()
	elif w.state=="pause": paused()
	elif w.state=="end": results()
	elif not w.free_cam: hud()
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if pick(get_local_mouse_position())!="" else Control.CURSOR_ARROW

func title():
	draw_texture_rect(grad,Rect2(0,0,855,810),false)
	box(65,68,34,4,GOLD)
	txt("Я Н Т А Р Н А Я   Д О Л И Н А",113,77,18,GOLD,0,true)
	txt("ТАНЧИКИ",58,175,97,CREAM,0,true)
	txt("Командный бой    /    5 на 5    /    Офлайн",67,218,21,DIM)
	txt("ВЫБЕРИТЕ МАШИНУ",67,309,17,GOLD,0,true)
	for i in 3:
		var x=66+i*155
		var r=Rect2(x,330,147,55)
		buttons[str(i)]=r
		draw_rect(r,Color("38484b") if i==w.choice or r.has_point(get_local_mouse_position()) else Color("16282fed"))
		if i==w.choice: box(x,382,147,3,CYAN)
		txt(i+1,x+13,365,16,CYAN if i==w.choice else DIM,0,true)
		txt(Sim.TYPES[i],x+37,365,21,CREAM,0,true)
	var k=w.choice
	txt(["Лёгкий  /  Быстрые импульсы","Средний  /  Баланс скорости и силы","Тяжёлый  /  Мощные залпы"][k],67,429,21,CREAM,0,true)
	var values=[Sim.HEALTH[k],Sim.SPEED[k],Sim.POWER[k]]
	for i in 3:
		var y=473+i*38
		txt(["Прочность","Скорость","Импульс"][i],67,y,18,DIM)
		box(212,y-11,245,6,Color("4a5355"))
		box(212,y-11,245*float(values[i])/[290.,15.,43.][i],6,CYAN)
		txt(int(values[i]),516,y,19,CREAM,2,true)
	button("play","В БОЙ       /       ENTER",66,603,303,64,true)
	button("exit","ВЫХОД",378,603,144,64)
	txt("Победы   %d     /     Матчи   %d" % [w.won,w.launched],67,717,17,DIM)
	txt("F11   Полный экран      •      M   Музыка",67,758,16,DIM)

func paused():
	box(0,0,1440,810,Color("051118a1"))
	box(365,82,710,646,PLATE)
	box(365,82,710,4,GOLD)
	txt("ПАУЗА",412,161,49,CREAM,0,true)
	txt("УПРАВЛЕНИЕ",413,215,16,GOLD,0,true)
	for i in 6:
		txt(["W S  /  A D","Мышь","ЛКМ  /  Пробел","ПКМ","C","F11"][i],413,255+i*41,18,CYAN,0,true)
		txt(["Ход и поворот","Обзор и прицел","Импульс","Приближение","Камера по курсу","Полный экран"][i],579,255+i*41,18)
	button("music","Музыка   "+("Вкл" if w.sound.songs else "Выкл"),784,212,243,50)
	button("sound","Эффекты   "+("Выкл" if w.sound.muted else "Вкл"),784,273,243,50)
	button("quality","Графика   "+("Низкая" if w.low else "Высокая"),784,334,243,50)
	button("sens","Мышь   %.1f×" % w.sensitivity,784,395,243,50)
	txt("Выиграйте бой, уничтожив все пять машин соперника.",413,522,20)
	txt("Если ваша машина разбита, вы займёте место союзника.",413,555,19,DIM)
	button("resume","ПРОДОЛЖИТЬ    /    ESC",413,611,350,62,true)
	button("menu","ЗАВЕРШИТЬ БОЙ",774,611,253,62)

func results():
	box(0,0,1440,810,Color("08141ccc"))
	var s=w.sim
	var col=[CYAN,RED,GOLD][s.winner]
	txt("Я Н Т А Р Н А Я   Д О Л И Н А",720,145,18,GOLD,1,true)
	txt(["ПОБЕДА","ПОРАЖЕНИЕ","НИЧЬЯ"][s.winner],720,252,85,col,1,true)
	txt("Осталось машин    %d   /   %d      •      Время   %02d:%02d" % [s.score[0],s.score[1],int(s.clock/60),int(s.clock)%60],720,310,24,CREAM,1)
	for i in 4:
		var x=300+i*210
		box(x+4,380,202,134,PLATE)
		txt(s.stats[i],x+105,448,45,CREAM,1,true)
		txt(["Импульсы","Попадания","Выбито машин","Разрушения"][i],x+105,486,19,DIM,1)
	button("play","ЕЩЁ БОЙ   /   R",403,601,312,64,true)
	button("menu","ВЫБОР МАШИНЫ",725,601,312,64)

func hud():
	var s=w.sim
	var u=s.units[s.human]
	if w.red>0:
		var c=Color(1,.13,.06,w.red)
		draw_rect(Rect2(0,0,1440,810),c,false,27)
	for e in s.units:
		if e.id==u.id or e.hp<=0: continue
		var point=w.xyz(e.pos,3.8)
		if w.cam.is_position_behind(point): continue
		if s.barrier(u.pos,e.pos)!=-1: continue
		var pt=w.cam.unproject_position(point)
		if pt.x<20 or pt.x>1420 or pt.y<80 or pt.y>702: continue
		var col=CYAN if e.team==0 else RED
		box(pt.x-47,pt.y-27,94,32,Color("07121bce"))
		txt(e.nick,pt.x,pt.y-7,16,Color.WHITE,1,true)
		box(pt.x-47,pt.y,94*float(e.hp)/Sim.HEALTH[e.kind],5,col)
	var time=ceili(Sim.ROUND-s.clock)
	box(491,22,458,58,PLATE)
	txt("%02d:%02d"%[int(time/60.),time%60],720,61,24,CREAM,1,true)
	for i in 2:
		var col=CYAN if i==0 else RED
		txt(s.score[i],522+i*396,63,29,col,1,true)
		for j in 5: box(550+i*241+j*21,46,16,11,col if j<s.score[i] else Color("435055"))
	if w.message_t>0: txt(w.message,720,119,21,CREAM,1,true,true)
	elif max(abs(u.pos.x),abs(u.pos.y))>66: txt("Граница долины",720,119,20,GOLD,1,true,true)
	for i in w.feed.size():
		var line=w.feed[i]
		if line[1]>0: txt(line[0],1405,57+32*i,19,CYAN if line[2]==0 else RED,2,true,true)
	var distance=32.
	if s.target>=0: distance=u.pos.distance_to(s.units[s.target].pos)
	var aim=w.xyz(u.pos+s.fwd(u.aim)*distance,1.65)
	var p=w.cam.unproject_position(aim) if not w.cam.is_position_behind(aim) else Vector2(720,350)
	if abs(angle_difference(u.aim,w.look))>.38: p=Vector2(720,350)
	var color=RED if s.target>=0 else Color.WHITE
	draw_arc(p,20,0,TAU,48,Color("0a141aaa"),5,true)
	draw_arc(p,20,-PI/2,-PI/2+TAU*(1-u.cool/Sim.COOLDOWN[u.kind]),48,color,2.4,true)
	draw_circle(p,3,color)
	for i in 4:
		var v=Vector2.RIGHT.rotated(i*PI/2)
		draw_line(p+v*13,p+v*28,color,2,true)
		if w.hit_timer>0:
			v=v.rotated(PI/4)
			draw_line(p+v*30,p+v*40,GOLD,4,true)
	box(33,667,315,112,PLATE)
	box(33,667,4,112,CYAN)
	txt(Sim.TYPES[u.kind].to_upper(),56,706,24,CREAM,0,true)
	txt("%d / %d"%[u.hp,Sim.HEALTH[u.kind]],325,705,21,CREAM,2,true)
	box(56,722,269,8,Color("3c5056"))
	box(56,722,269.*u.hp/Sim.HEALTH[u.kind],8,CYAN if u.hp>60 else RED)
	txt("Импульс",56,760,17,DIM)
	txt("ГОТОВ" if u.cool<=0 else "%.1f с"%u.cool,325,760,17,GOLD,2,true)
	if s.clock<14:
		txt("WASD   Ход      Мышь   Обзор      ЛКМ   Огонь      ПКМ   Зум      Esc   Пауза",753,769,17,CREAM,1,true,true)
	var ctr=Vector2(1299,669)
	box(1187,557,224,224,PLATE)
	draw_rect(Rect2(1187,557,224,224),Color("becdcd99"),false,1)
	for j in range(-2,3):
		box(1295+j*35,563,8,212,Color("304047"))
		box(1193,665+j*38,212,8,Color("304047"))
	for obj in s.props:
		if obj.hp>0 and obj.heavy:
			draw_rect(Rect2(ctr+obj.box.position*1.45,obj.box.size*1.45),Color("a28b64"))
	for e in s.units:
		if e.hp<=0: continue
		var pos=ctr+e.pos*1.45
		if e.id==u.id:
			var dir=s.fwd(w.look)
			var side=dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([pos+dir*11,pos-dir*6+side*7,pos-dir*6-side*7]),Color.WHITE)
		else: draw_circle(pos,5,CYAN if e.team==0 else RED)

