extends Control
const Batch = preload("res://batch.gd")
const Keys = preload("res://bindings.gd").KEYS
const INK := Color("0b191df0")
const TEXT := Color("fff3d8")
const YELLOW := Color("ffbc48")
const MINT := Color("88ebcf")
const RED := Color("ff7657")
var source: Node
var font := ThemeDB.fallback_font

func _print(at: Vector2, text: String, px: int, color: Color = TEXT, centered := false) -> void:
	if centered:
		at.x -= font.get_string_size(text,0,-1,px).x*.5
	draw_string(font,at.round(),text,0,-1,px,color)

func _card(p: Vector2, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(p,Vector2(w,h)),INK)
	draw_rect(Rect2(p,Vector2(4,h)),color)

func _tag(p: Vector2, text: String, color: Color) -> void:
	var w := font.get_string_size(text,0,-1,17).x+32.
	_card(p-Vector2(w*.5,19.),w,38.,color)
	_print(p+Vector2(0,6),text,17,color,true)

func _dial(mid: Vector2, key: String) -> void:
	var batch: Batch = source.batch
	var s := batch.s
	var value: float = s[key.get_slice(".",1)]
	var label: String = "%s     %.2f" % [Keys[key][2],value]
	if key=="KT02.cold": label += "    /    %.2f °C" % batch.cold_setting()
	if key=="KT02.rate": label += "    /    %.2f л/с" % (value*1.5)
	if (key.begins_with("KT01") and s.phase>Batch.MIX) or (key=="KT02.cold" and s.phase>Batch.COOL):
		_tag(mid+Vector2(0,58),label+"    •    Зафиксировано",TEXT)
		return
	var held: bool = source.drag_key==key
	var tint := YELLOW if held else MINT
	var at := mid+Vector2(-220,40)
	_card(at,440,88,tint)
	_print(at+Vector2(220,25),label,18,tint,true)
	draw_rect(Rect2(at+Vector2(21,41),Vector2(398,3)),Color("49625f"))
	for i in 5:
		draw_rect(Rect2(at+Vector2(20+i*99.5,38),Vector2(2,9)),TEXT)
	draw_rect(Rect2(at+Vector2(18+(value-1.)*99.5,34),Vector2(6,17)),tint)
	var help := "Тяните вверх или вниз     •     Отпустите ЛКМ" if held else "Тяните ЛКМ    •    Колесо точнее    •    E / ПКМ  + / −"
	_print(at+Vector2(220,74),help,16,TEXT,true)

# The marker follows the measured value, not the position of the dial.
func _meter(at: Vector2, span: float) -> void:
	var batch: Batch = source.batch
	var pressure: bool = batch.s.phase==Batch.MIX
	var goal := batch.pressure_target() if pressure else batch.cooling_target()
	var tolerance := batch.pressure_tolerance() if pressure else batch.cold_tolerance()
	var actual: float = batch.s.p if pressure else batch.s.temp
	var valid := absf(actual-goal)<=tolerance+.000001
	var units := "бар" if pressure else "°C"
	_print(at+Vector2(0,18),"%.2f %s" % [actual,units],18,MINT if valid else YELLOW)
	var limits := "Допуск   %.2f … %.2f %s" % [goal-tolerance,goal+tolerance,units]
	_print(at+Vector2(span-font.get_string_size(limits,0,-1,16).x,18),limits,16,TEXT)
	# Keep the tolerance band visible even for very narrow targets.
	var offset := clampf((actual-goal)/tolerance,-4.,4.)
	draw_rect(Rect2(at+Vector2(0,32),Vector2(span,6)),Color("405858"))
	draw_rect(Rect2(at+Vector2(span*.375,32),Vector2(span*.25,6)),MINT)
	draw_rect(Rect2(at+Vector2((span-4.)*(.5+offset/8.),27),Vector2(4,16)),TEXT if valid else YELLOW)

func _direction(key: String, scale_px: float) -> void:
	if not source.drag_key.is_empty() or key==source.aimed:
		return
	var camera: Camera3D = source.walker.camera
	var p: Vector3 = Vector3(-19.48,1.92,7.42) if key=="stock" else source.point(key)
	var eye := camera.global_position
	var side := 1. if eye.x>0 else -1.
	var foot := source.walker.global_position as Vector3
	var stock := key=="stock"
	var stairs := absf(foot.x)>9.15 and absf(foot.x)<11.88 and foot.z<7.5 and foot.z> -3.25
	var label := key.left(4).replace("KT","КТ–")
	if p.y>4. and foot.y<4.36:
		label = "НАВЕРХ"
		p = Vector3(10.48*side,5.63,-3.45) if stairs else Vector3(10.48*side,1.1,7.53)
	elif p.y>4. and foot.z> -9.83:
		label = "ВХОД"
		p = Vector3(9.70*side,5.63,-10.0)
	elif p.y<4. and foot.y>4.36 and foot.z< -9.83:
		label = "ВЫХОД"
		p = Vector3(9.70*side,5.63,-9.6)
	elif p.y<4. and foot.y>.22:
		label = "ВНИЗ"
		p = Vector3(10.48*side,1.1,7.53) if stairs else Vector3(10.48*side,5.63,-3.45)
	elif stock:
		label = "ПРИЁМКА"
		if foot.z<8.9 and foot.x> -12.:
			p = Vector3(-8.1,1.55,9.54) if foot.z>6.75 and foot.x< -6.8 else Vector3(-8.1,1.55,7.92)
			label = "БЫТОВКА"
		elif foot.x> -12.:
			p = Vector3(-12.4,1.55,10.5)
		elif foot.x< -21.8:
			p = Vector3(-21.0,1.55,10.5)
		elif foot.x< -17.3 and foot.z<10.35:
			return
	elif key=="KT01.load" and not source.batch.s.tutorial:
		if foot.x< -22.5:
			p = Vector3(-21.5,1.55,10.5)
			label = "ПРИЁМКА"
		elif foot.x< -12.:
			p = Vector3(-11.4,1.55,10.5)
			label = "БЫТОВКА"
		elif foot.z>9.:
			p = Vector3(-8.1,1.55,8.06)
			label = "ЦЕХ"
		elif foot.x< -7.:
			p = Vector3(-5.65,1.55,7.9)
			label = "R–01"
	var meters := eye.distance_to(p)
	if meters<(2.45 if label.begins_with("КТ") else .82):
		return
	var screen := size/scale_px
	var center := screen*.5
	var xy := camera.unproject_position(p)/scale_px
	var off := camera.is_position_behind(p) or not Rect2(Vector2(96,310),screen-Vector2(192,450)).has_point(xy)
	if off:
		var right := (p-eye).dot(camera.global_basis.x)>0.
		xy = Vector2(screen.x-99 if right else 99,center.y)
		_tag(xy,(label+"   >" if right else "<   "+label),YELLOW)
	else:
		var c := xy.round()
		draw_circle(c,8,INK)
		draw_arc(c,6,0,TAU,24,YELLOW,2.5,true)
		_tag(c-Vector2(0,34),"%s    %d м" % [label,ceili(meters)],YELLOW)

func _draw() -> void:
	if size.x<250 or size.y<200:
		return
	var factor := clampf(minf(size.x/1420.,size.y/800.),.48,1.85)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*factor)
	var screen := size/factor
	var mid := screen*.5
	var s: Dictionary = source.batch.s
	var goal: Array = source.batch.goal()
	var tint := RED if s.risk>0.0 else YELLOW
	var seconds := ceili(Batch.LIMIT-s.elapsed)
	var clock := "%02d:%02d" % [seconds/60,seconds%60]
	if s.phase>=Batch.WON:
		var ok: bool = s.phase==Batch.WON
		var col := MINT if ok else RED
		draw_rect(Rect2(Vector2.ZERO,screen),Color(0,0,0,.40))
		_card(mid-Vector2(305,144),610,288,col)
		_print(mid-Vector2(0,98),"УЧЕБНАЯ СМЕНА      •      ЗАКАЗ   084",17,col,true)
		_print(mid-Vector2(0,39),"ПАРТИЯ ПРИНЯТА" if ok else "СМЕНА СОРВАНА",34,TEXT,true)
		_print(mid+Vector2(0,5),goal[1],22,col,true)
		_print(mid+Vector2(0,52),"%.1f л    /    %d с    /    Остановов  %d    /    Возвратов  %d" % [s.delivered,ceili(s.elapsed),s.stops,s.repeat_count],17,TEXT,true)
		_print(mid+Vector2(0,110),"R    Повторить смену           M    В меню",19,col,true)
		return
	var pos := Vector2(22,22)
	if source.get_parent().stats.visible:
		pos.y += 60
	var title: String = "ОБУЧЕНИЕ   /   084   •   К–08   •   20 Л   /   "+Batch.STEPS[s.phase]
	var width := maxf(413.,maxf(font.get_string_size(title,0,-1,16).x,font.get_string_size(goal[1],0,-1,19).x)+42.)
	var measured: bool = s.phase in [Batch.MIX,Batch.COOL]
	var height := 146. if measured else 86.
	_card(pos,width,height,tint)
	_print(pos+Vector2(19,30),title,16,tint)
	_print(pos+Vector2(19,64),goal[1],19)
	if measured: _meter(pos+Vector2(19,80),width-38.)
	if s.phase in [Batch.MIX,Batch.POUR,Batch.COOL,Batch.FINISH]:
		draw_rect(Rect2(pos+Vector2(4,height-4),Vector2((width-4)*s.progress,4)),MINT)
	_card(Vector2(screen.x-184,22),162,55,MINT if seconds>45 else RED)
	_print(Vector2(screen.x-162,57),"СМЕНА",14,MINT)
	_print(Vector2(screen.x-96,60),clock,24)
	if s.phase==Batch.IDLE:
		_tag(Vector2(mid.x,screen.y-46),"E / ЛКМ    Действие       H    Свободный обход       F1    Управление",TEXT)
	if s.risk>0.:
		var warning := "Сбросьте обороты" if s.phase==Batch.MIX else "Убавьте холод"
		_tag(Vector2(mid.x,254),"АВАРИЯ    /    %s    •    %.1f с до срыва" % [warning,7.-s.risk],RED)
	_direction(goal[0],factor)
	var key: String = source.aimed if source.drag_key.is_empty() else source.drag_key
	draw_circle(mid,5.,INK)
	draw_circle(mid,2.6,TEXT)
	if key!="":
		draw_arc(mid,10,0,TAU,32,MINT,2.,true)
		var b: Array = Keys[key]
		var prompt: String = b[2]
		match b[1]:
			"dial":
				_dial(mid,key)
				prompt = ""
			"toggle": prompt = "E    "+prompt+("    /    ВКЛ" if s[key.get_slice(".",1)] else "    /    ВЫКЛ")
			"lamp": prompt += "    /    ИНДИКАТОР"
			_: prompt = "E    "+prompt
		if not prompt.is_empty(): _tag(mid+Vector2(0,57),prompt,MINT)
	if source.message_t>0. and not (key in Batch.DIALS and source.message.ends_with(" / 5")):
		_tag(Vector2(mid.x,screen.y-102),source.message,TEXT)
