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

const Language=preload("res://scripts/language.gd")
func loc(key):
	return key if w and w.russian else Language.EN.get(key,key)

# Keep menus centered and move the thumb controls towards the screen edges.
# Leave a margin for rounded corners and camera cutouts.
var edge: Vector2:
	get: return (position-Vector2(68,18)).max(Vector2.ZERO)

func _ready():
	size=Vector2(1440,810)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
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
		box(-position.x,-position.y,1440+2*position.x,810+2*position.y,INK)
		txt(loc("Т А Н Ч И К И"),720,401,43,CREAM,1,true)
		txt(loc("ЯНТАРНАЯ ДОЛИНА    /    ЗАГРУЗКА"),720,449,17,GOLD,1,true)
		return
	if w.state=="menu": title()
	elif w.state in ["queue","disconnected"]: matchmaking()
	elif w.state=="pause": paused()
	elif w.state=="end": results()
	elif not w.free_cam: hud()
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if pick(get_local_mouse_position())!="" else Control.CURSOR_ARROW

func title():
	var top=-position.y
	var bottom=810+position.y
	# A slanted ink panel with an amber seam: the valley stays visible behind the tank.
	draw_colored_polygon(PackedVector2Array([Vector2(-position.x,top),Vector2(612,top),Vector2(548,bottom),Vector2(-position.x,bottom)]),Color("0a1418e8"))
	draw_line(Vector2(612,top),Vector2(548,bottom),GOLD,3,true)
	var tag=loc("ЯНТАРНАЯ ДОЛИНА")
	var tag_w=bold.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+28
	box(62,46,tag_w,30,GOLD)
	txt(tag,76,67,17,INK,0,true)
	txt(loc("ТАНЧИКИ"),56,156,104 if w.russian else 96,CREAM,0,true,true)
	txt(loc("Захват точек  •  5 на 5"),64,196,20,DIM)
	var mouse=get_local_mouse_position()
	for i in 3:
		var r=Rect2(62,224+i*64,452,56)
		buttons[str(i)]=r
		var on=i==w.choice
		draw_rect(r,CREAM if on else (Color("233841") if r.has_point(mouse) else Color("14242bd9")))
		box(62,r.position.y,7,56,GOLD if on else Color("3a4b51"))
		box(84,r.position.y+12,32,32,GOLD if on else Color("0a1418"))
		txt(i+1,100,r.position.y+35,18,INK if on else DIM,1,true)
		txt(loc(Sim.TYPES[i]),134,r.position.y+37,24,INK if on else CREAM,0,true)
		txt(loc(["Лёгкий","Средний","Тяжёлый"][i]),496,r.position.y+35,16,Color("5a4a2e") if on else DIM,2)
	var k=w.choice
	var values=[Sim.HEALTH[k],Sim.SPEED[k],Sim.POWER[k]]
	for i in 3:
		var y=443+i*32
		txt([loc("Прочность"),loc("Скорость"),loc("Урон")][i],64,y,17,DIM)
		var filled=roundi(10.*float(values[i])/[290.,15.,43.][i])
		for j in 10: box(196+j*25,y-13,20,12,GOLD if j<filled else Color("2c3b40"))
		txt(int(values[i]),514,y,18,CREAM,2,true)
	box(64,526,62,22,Color("2c3b40"))
	txt(loc("НАВЫК"),95,543,13,GOLD,1,true)
	txt([loc("Рывок   •   Ускорение на 4,5 с"),loc("Темп   •   Быстрая перезарядка на 5 с"),loc("Щит   •   На 68% меньше урона на 4 с")][k],138,543,16,CREAM)
	# Quick match: the big amber slab with a key cap; the rest are quieter.
	var q=Rect2(62,570,452,82)
	buttons["quick"]=q
	var hot=q.has_point(mouse)
	draw_rect(q,Color("ffd27a") if hot else GOLD)
	box(62,646,452,6,Color("c98a2a"))
	txt(loc("БЫСТРЫЙ БОЙ"),86,612,30,INK,0,true)
	txt(loc("Онлайн  •  5 на 5"),87,635,15,Color("5a3f12"))
	if not w.touch: keycap("Q",470,592,INK,GOLD)
	small_button("play",loc("С БОТАМИ"),62,664,220,54,"Enter")
	if OS.has_feature("web"): small_button("music",loc("МУЗЫКА ")+("+" if w.sound.songs else "−"),294,664,220,54,"M")
	else: small_button("exit",loc("ВЫХОД"),294,664,220,54,"")
	txt(loc("Победы %d  •  Матчи %d") % [w.won,w.launched],64,748,16,DIM)
	txt(loc("Ход слева   •   Обзор свайпом   •   Огонь справа") if w.touch else loc("F11   Полный экран      •      M   Музыка"),64,776,14,Color("8d9a9c"))
	small_button("lang","ENGLISH" if w.russian else "РУССКИЙ",1236,40,160,50,"")

func keycap(label,x,y,fg,bg):
	draw_rect(Rect2(x-1,y-1,30,30),fg,false,2)
	txt(label,x+14,y+21,16,fg,1,true)

func small_button(key,label,x,y,a,h,hint):
	var r=Rect2(x,y,a,h)
	buttons[key]=r
	var over=r.has_point(get_local_mouse_position())
	draw_rect(r,Color("2a3c44") if over else Color("14242bf0"))
	draw_rect(r,GOLD if over else Color("3e5157"),false,2)
	var shown=hint!="" and not w.touch
	txt(label,x+(a-(40 if shown else 0))/2.,y+h*.5+7,18,CREAM,1,true)
	if shown: txt(hint,x+a-16,y+h*.5+6,13,DIM,2,true)

func matchmaking():
	box(-position.x,-position.y,1440+2*position.x,810+2*position.y,Color("0611179a"))
	box(395,213,650,384,PLATE)
	box(395,213,650,4,CYAN if w.state=="queue" else RED)
	txt("ONLINE    /    5 vs 5",720,271,18,GOLD,1,true)
	if w.state=="queue":
		var title="ПОИСК СОПЕРНИКА" if w.net.mine else "СОЕДИНЕНИЕ"
		if w.net.phase!="queue": title="СОЗДАЁМ МАТЧ"
		txt(loc(title),720,338,38,CREAM,1,true)
		var elapsed=int((Time.get_ticks_msec()-w.net.wait_started)/1000.)
		var t=w.clock*3
		draw_arc(Vector2(650,398),16,t,t+4.8,28,CYAN,4,true)
		txt("%02d:%02d"%[int(elapsed/60.),elapsed%60],739,407,27,CYAN,1,true)
		txt(loc("Вы и 4 бота против игрока и 4 ботов"),720,464,20,DIM,1)
		button("menu",loc("ОТМЕНА"),576,499,288,62)
	else:
		txt(loc("СОПЕРНИК ВЫШЕЛ" if w.net_error=="left" else "НЕТ СОЕДИНЕНИЯ"),720,354,39,CREAM,1,true)
		txt(loc("Матч не засчитан"),720,418,21,DIM,1)
		button("quick",loc("НОВЫЙ ПОИСК"),444,498,272,62,true)
		button("menu",loc("В МЕНЮ"),728,498,266,62)

func paused():
	box(-position.x,-position.y,1440+2*position.x,810+2*position.y,Color("051118a1"))
	button("lang","ENGLISH" if w.russian else "РУССКИЙ",1224,38,172,54)
	box(365,82,710,646,PLATE)
	box(365,82,710,4,GOLD)
	txt(loc("Матч продолжается" if w.net else "ПАУЗА"),412,161,39 if w.net else 49,CREAM,0,true)
	txt(loc("УПРАВЛЕНИЕ"),413,215,16,GOLD,0,true)
	if w.touch:
		for i in 6:
			txt([loc("Джойстик"),loc("Свайп"),loc("Огонь"),loc("Зум"),loc("Пауза"),loc("Навык")][i],413,255+i*41,18,CYAN,0,true)
			txt([loc("Ход по камере"),loc("Обзор и прицел"),loc("Удерживайте"),loc("Приближение"),loc("В левом углу"),loc("Кнопка над зумом")][i],579,255+i*41,18)
	else:
		for i in 7:
			txt(["W  /  S","A  /  D",loc("Мышь"),loc("ЛКМ  /  Пробел"),loc("ПКМ"),"C","E"][i],413,252+i*37,18,CYAN,0,true)
			txt([loc("Ход по камере"),loc("Поворот с камерой"),loc("Обзор и прицел"),loc("Выстрел"),loc("Приближение"),loc("Камера по курсу"),loc("Навык машины")][i],579,252+i*37,18)
	button("music",loc("Музыка   ")+(loc("Вкл") if w.sound.songs else loc("Выкл")),784,212,243,50)
	button("sound",loc("Эффекты   ")+(loc("Выкл") if w.sound.muted else loc("Вкл")),784,273,243,50)
	button("quality",loc("Графика   ")+(loc("Низкая") if w.low else loc("Высокая")),784,334,243,50)
	button("sens",loc("Чувствительность   %.1f×") % w.sensitivity,784,395,243,50)
	txt(loc("Удерживайте круги без соперников. Цель — 420 очков."),413,522,20)
	txt(loc("Точка даёт 1 очко/с, золотая ×2. За машину +7. Возврат через 5 с."),413,555,19,DIM)
	button("resume",loc("ПРОДОЛЖИТЬ") if w.touch else loc("ПРОДОЛЖИТЬ    /    ESC"),413,611,350,62,true)
	button("menu",loc("ВЫЙТИ ИЗ БОЯ" if w.net else "ЗАВЕРШИТЬ БОЙ"),774,611,253,62)

func results():
	box(-position.x,-position.y,1440+2*position.x,810+2*position.y,Color("08141ccc"))
	var s=w.sim
	var col=[CYAN,RED,GOLD][s.winner]
	txt(loc("Я Н Т А Р Н А Я   Д О Л И Н А"),720,145,18,GOLD,1,true)
	txt([loc("ПОБЕДА"),loc("ПОРАЖЕНИЕ"),loc("НИЧЬЯ")][s.winner],720,252,85,col,1,true)
	txt(loc("Очки команд    %d   /   %d      •      Время   %02d:%02d") % [s.points[0],s.points[1],int(s.clock/60),int(s.clock)%60],720,310,24,CREAM,1)
	for i in 4:
		var x=300+i*210
		box(x+4,380,202,134,PLATE)
		txt(s.stats[i],x+105,448,45,CREAM,1,true)
		txt([loc("Выстрелы"),loc("Попадания"),loc("Выбито машин"),loc("Разрушения")][i],x+105,486,19,DIM,1)
	button("play",loc("НОВЫЙ ПОИСК") if w.net else (loc("ЕЩЁ БОЙ") if w.touch else loc("ЕЩЁ БОЙ   /   R")),403,601,312,64,true)
	button("menu",loc("ВЫБОР МАШИНЫ"),725,601,312,64)

func hud():
	var s=w.sim
	var u=s.units[s.human]
	if w.red>0:
		# A soft vignette: stacked thin frames that fade towards the centre.
		var full=Rect2(-position,size+2*position)
		for i in 8:
			draw_rect(full.grow(-i*7-3.5),Color(1,.13,.06,w.red*.42*(1-i/8.)),false,7)
	var inside=-1
	for i in 3:
		var z=s.zones[i]
		var point=w.xyz(z.pos,6.6)
		var d=u.pos.distance_to(z.pos)
		if d<Sim.RADIUS and u.hp>0: inside=i
		if d<13 or w.cam.is_position_behind(point): continue
		var loc=w.cam.unproject_position(point)-position
		if loc.y<139 or loc.y>540 or loc.x<35-position.x or loc.x>1405+position.x: continue
		var col=[CYAN,RED,CREAM][z.owner]
		draw_circle(loc,17,PLATE)
		draw_arc(loc,17,0,TAU,32,GOLD if i==s.bonus else col,2,true)
		txt(z.label,loc.x,loc.y+7,20,col,1,true)
	for e in s.units:
		if e.id==u.id or e.hp<=0: continue
		var point=w.xyz(w.pose(e)[0],3.8)
		if w.cam.is_position_behind(point): continue
		if s.barrier(u.pos,e.pos)!=-1: continue
		var pt=w.cam.unproject_position(point)-position
		if pt.x<20-position.x or pt.x>1420+position.x or pt.y<80 or pt.y>702: continue
		var col=CYAN if e.team==0 else RED
		box(pt.x-47,pt.y-27,94,32,Color("07121bce"))
		var rival=s.duel and e.id==5-s.human
		txt(loc("СОПЕРНИК" if rival else e.nick),pt.x,pt.y-7,15 if rival else 16,GOLD if rival else Color.WHITE,1,true)
		box(pt.x-47,pt.y,94*float(e.hp)/Sim.HEALTH[e.kind],5,col)
	var time=ceili(Sim.ROUND-s.clock)
	box(480,18,480,62,PLATE)
	txt("%02d:%02d"%[int(time/60.),time%60],720,55,26,CREAM,1,true)
	for i in 2:
		var col=CYAN if i==0 else RED
		txt(s.points[i],531+i*378,57,32,col,1,true)
		box(490+i*256,69,204,5,Color("3c5056"))
		var width=204*minf(1.,float(s.points[i])/Sim.GOAL)
		box(490 if i==0 else 950-width,69,width,5,col)
		for j in 5: box(583+i*204+j*15,42,10,9,col if j<s.score[i] else Color("435055"))
	for i in 3:
		var z=s.zones[i]
		var x=661+i*59
		var col=[CYAN,RED,CREAM][z.owner]
		box(x-27,83,54,34,PLATE)
		txt(z.label+("×2" if i==s.bonus else ""),x,106,18,GOLD if i==s.bonus else col,1,true)
		box(x-27,113,54*abs(z.value),4,CYAN if z.value>0 else RED)
		if z.contested: draw_rect(Rect2(x-27,83,54,34),GOLD,false,2)
	if w.net and w.net.countdown>0:
		txt(loc("Начало через %d")%ceili(w.net.countdown),720,217,34,GOLD,1,true,true)
	elif w.net and not w.net.fake and Time.get_ticks_msec()-w.net.last_packet>1400:
		txt(loc("Связь прерывается…"),720,185,20,GOLD,1,true,true)
	if u.hp<=0:
		box(488,298,464,88,PLATE)
		txt(loc("ПОДКРЕПЛЕНИЕ ЧЕРЕЗ %d С")%ceili(u.respawn),720,352,26,GOLD,1,true)
	elif inside>=0:
		var z=s.zones[inside]
		var state=loc("Спорная точка") if z.contested else (loc("Удержание") if z.owner==0 else loc("Захват"))
		txt(state+"   "+z.label,720,154,22,GOLD if z.contested else CYAN,1,true,true)
	elif w.message_t>0: txt(w.message,720,154,21,CREAM,1,true,true)
	elif max(abs(u.pos.x),abs(u.pos.y))>66: txt(loc("Граница долины"),720,154,20,GOLD,1,true,true)
	for i in w.feed.size():
		var line=w.feed[i]
		if line[1]>0: txt(line[0],1405+edge.x,(275-edge.y if w.touch else 57)+32*i,19,CYAN if line[2]==0 else RED,2,true,true)
	var skill=loc(Sim.SKILLS[u.kind]).to_upper()
	var eta=u.active if u.active>0 else u.charge
	var accent=CYAN if u.active>0 else (DIM if u.charge>0 else GOLD)
	if not w.touch:
		box(33,610,315,48,PLATE)
		txt("E    "+skill,56,642,19,accent,0,true)
		txt(loc("%.1f с")%eta if eta>0 else loc("ГОТОВ"),325,642,18,accent,2,true)
	var distance=32.
	if s.target>=0: distance=u.pos.distance_to(s.units[s.target].pos)
	var at=w.pose(u)
	var aim=w.xyz(at[0]+s.fwd(at[2])*distance,1.65)
	var p=w.cam.unproject_position(aim)-position if not w.cam.is_position_behind(aim) else Vector2(720,350)
	if abs(angle_difference(u.aim,w.look))>.38: p=Vector2(720,350)
	var color=RED if s.target>=0 else Color.WHITE
	if u.hp<=0: p=-position-Vector2(150,150)
	if w.hit_timer>0: txt("−%d"%w.damage,p.x+46,p.y-36,24,GOLD,0,true,true)
	draw_arc(p,20,0,TAU,48,Color("0a141aaa"),5,true)
	draw_arc(p,20,-PI/2,-PI/2+TAU*(1-u.cool/Sim.COOLDOWN[u.kind]),48,color,2.4,true)
	draw_circle(p,3,color)
	for i in 4:
		var v=Vector2.RIGHT.rotated(i*PI/2)
		draw_line(p+v*13,p+v*28,color,2,true)
		if w.hit_timer>0:
			v=v.rotated(PI/4)
			draw_line(p+v*30,p+v*40,GOLD,4,true)
	if w.touch:
		for pair in [[w.stick_center,103.],[w.fire_center,85.],[w.scope_center,57.],[w.skill_center,57.],[w.pause_center,43.]]:
			draw_circle(pair[0],pair[1],Color("0a141aaa"))
			draw_arc(pair[0],pair[1],0,TAU,64,Color("ffffffe0"),3,true)
		draw_circle(w.stick_center+w.stick*72,40,Color("d9eeeebf"))
		box(w.pause_center.x-13,w.pause_center.y-16,9,32,CREAM)
		box(w.pause_center.x+4,w.pause_center.y-16,9,32,CREAM)
		txt(loc("ОГОНЬ"),w.fire_center.x,w.fire_center.y+9,28,GOLD if u.cool<=0 else DIM,1,true)
		txt(skill,w.skill_center.x,w.skill_center.y+(7 if eta<=0 else -3),16,accent,1,true)
		if eta>0: txt("%.1f"%eta,w.skill_center.x,w.skill_center.y+22,18,accent,1,true)
		txt(loc("ЗУМ"),w.scope_center.x,w.scope_center.y+8,22,CYAN if w.zoom else CREAM,1,true)
		draw_set_transform(Vector2(102,-636)-edge)
	box(33,667,315,112,PLATE)
	box(33,667,4,112,CYAN)
	txt(loc(Sim.TYPES[u.kind]).to_upper(),56,706,24,CREAM,0,true)
	txt("%d / %d"%[u.hp,Sim.HEALTH[u.kind]],325,705,21,CREAM,2,true)
	box(56,722,269,8,Color("3c5056"))
	box(56,722,269.*u.hp/Sim.HEALTH[u.kind],8,CYAN if u.hp>60 else RED)
	txt(loc("Огонь"),56,760,17,DIM)
	txt(loc("ГОТОВ") if u.cool<=0 else loc("%.1f с")%u.cool,325,760,17,GOLD,2,true)
	draw_set_transform(Vector2.ZERO)
	if w.touch:
		if s.clock<8: txt(loc("Проведите пальцем для обзора"),720,761,23,CREAM,1,true,true)
		draw_set_transform(Vector2(edge.x,-536-edge.y))
	elif s.clock<14:
		txt(loc("W S   Ход по камере     A D   Поворот     Мышь   Обзор     ЛКМ   Огонь     ПКМ   Зум     Esc   Пауза"),753,769,17,CREAM,1,true,true)
	var ctr=Vector2(1299,669)
	box(1187,557,224,224,PLATE)
	draw_rect(Rect2(1187,557,224,224),Color("becdcd99"),false,1)
	for j in range(-2,3):
		box(1295+j*35,563,8,212,Color("304047"))
		box(1193,665+j*38,212,8,Color("304047"))
	for obj in s.props:
		if obj.hp>0 and obj.heavy:
			draw_rect(Rect2(ctr+obj.box.position*1.45,obj.box.size*1.45),Color("a28b64"))
	for i in 3:
		var z=s.zones[i]
		var pos=ctr+z.pos*1.45
		var col=[CYAN,RED,CREAM][z.owner]
		draw_arc(pos,13,0,TAU,36,GOLD if i==s.bonus else col,2,true)
		txt(z.label,pos.x,pos.y-17,15,col,1,true,true)
	for e in s.units:
		if e.hp<=0: continue
		var pos=ctr+e.pos*1.45
		if e.id==u.id:
			# View cone, then the hull with a notch at its front.
			var view=s.fwd(w.look)
			draw_colored_polygon(PackedVector2Array([pos,pos+view.rotated(.42)*30,pos+view.rotated(-.42)*30]),Color(1,1,1,.16))
			var dir=s.fwd(e.angle)
			var side=dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([pos+dir*10,pos+dir*4+side*6,pos-dir*7+side*6,pos-dir*7-side*6,pos+dir*4-side*6]),Color.WHITE)
			draw_line(pos,pos+s.fwd(e.aim)*14,INK,2,true)
		else:
			if s.duel and e.id==5-s.human: draw_arc(pos,8,0,TAU,20,GOLD,2,true)
			draw_circle(pos,5,CYAN if e.team==0 else RED)

