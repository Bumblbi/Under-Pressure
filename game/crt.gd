extends Control

# Four pages in one viewport, sampled through the original CRT faces.
const Batch = preload("res://batch.gd")
const GREEN := Color("78f5c2")
const AMBER := Color("ffc362")
const RED := Color("ff7559")
const NAMES := ["КТ–01    СИНТЕЗ","КТ–02    ХОЛОД","КТ–04    ПРОБА","КТ–06    ОТК"]
var batch: Batch
var font := ThemeDB.fallback_font

func _draw() -> void:
	var s := batch.s
	var state := s.phase as int
	var loading: bool = not s.tutorial and (state==Batch.IDLE or state==Batch.MIX and not s.committed)
	var danger: bool = not s.tutorial and batch.danger()
	var stage_name: String = "ЗАГРУЗКА" if loading else Batch.STEPS[state]
	var color := RED if s.risk>0.0 or state==Batch.LOST or danger else GREEN
	for i in 4:
		draw_set_transform(Vector2(i%2*550, (i/2)*316))
		draw_rect(Rect2(0,0,550,316),Color("061912"))
		draw_rect(Rect2(22,67,506,3),Color("285848"))
		draw_string(font,Vector2(24,50),NAMES[i],0,-1,36,GREEN)
		draw_string(font,Vector2(355,48),"№ %03d" % s.job_id,2,168,30,AMBER)
		var value: String
		var bottom: String
		var level: float
		var line := stage_name
		match i:
			0:
				value = "%.2f бар" % s.p
				bottom = "Подача %.2f   /   Обороты %.2f" % [s.feed,s.speed]
				level = s.p/6.
				if loading:
					value = "%d / 3" % s.loads.size()
					bottom = s.product if state==Batch.IDLE else "Пуск мешалки"
					level = s.loads.size()/3.
				elif danger:
					value = "СТОП"
					bottom = "До срыва    %.1f с" % batch.hazard_left()
				elif state==Batch.MIX:
					var goal := batch.pressure_target()
					var tol := batch.pressure_tolerance()
					line = "Допуск   %.2f … %.2f бар" % [goal-tol,goal+tol]
			1:
				value = "%.2f °C" % s.temp
				bottom = "Холод %.2f    /    %.2f °C" % [s.cold,batch.cold_setting()]
				level = (s.temp+24.)/48.
				if state in [Batch.POUR,Batch.COOL]:
					var goal := batch.cooling_target()
					var tol := batch.cold_tolerance()
					line = "Допуск   %.1f … %.1f °C" % [goal-tol,goal+tol]
				elif state in [Batch.OUT,Batch.FINISH,Batch.WON]:
					value = "%.1f л" % s.delivered
					bottom = "Выпуск %.2f    /    %.2f л/с" % [s.rate,s.rate*1.5]
					level = s.delivered/Batch.TARGET
			2:
				value = "ОБРАЗЕЦ" if state in [Batch.CHECK,Batch.PERMIT] else ("ДОПУСК" if state>=Batch.READY and state<Batch.LOST else ("К–08" if s.tutorial else "ЖДЁМ"))
				bottom = "R–01   /   %.2f бар" % s.p
				level = s.p/6.
			_:
				value = "ПРОВЕРКА" if state==Batch.QC else ("ГОДНО" if state>=Batch.RELEASE and state<Batch.LOST else ("К–08" if s.tutorial else "ЖДЁМ"))
				bottom = "R–02   /   %.1f °C" % s.temp
				level = batch.pressure_b()/6.
		draw_string(font,Vector2(23,150),value,0,-1,68,color)
		for j in 28:
			draw_rect(Rect2(23+j*18,170,14,24),color if j<roundf(level*28) else Color("184033"))
		draw_string(font,Vector2(23,242),bottom,0,505,31,GREEN)
		draw_string(font,Vector2(23,292),line,0,505,31,AMBER)
		for y in range(0,316,5):
			draw_line(Vector2(0,y),Vector2(550,y),Color(0,0,0,.115),1.)
