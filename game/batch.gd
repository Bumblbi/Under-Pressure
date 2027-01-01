extends RefCounted

# Host-owned trial run. Timings and values are fictional gameplay settings.
enum { IDLE, MIX, SAMPLE, CHECK, PERMIT, READY, POUR, COOL, LAB, QC, RELEASE, OUT, FINISH, WON, LOST }
const LIMIT := 300.0
const TARGET := 20.0
const DIALS := ["KT01.feed","KT01.speed","KT02.cold","KT02.rate"]
const STEPS := ["ПУСК","СИНТЕЗ","ПРОБА","СВЕРКА","ДОПУСК","ПЕРЕДАЧА","ПЕРЕЛИВ","ХОЛОД","АНАЛИЗ","ОТК","РАЗРЕШЕНИЕ","ВЫПУСК","РОЗЛИВ","ВЫПОЛНЕНО","СРЫВ"]
var s: Dictionary

func _init() -> void:
	reset()

func reset() -> void:
	s = {tutorial=true, duration=LIMIT, cold_goal=3., pressure_goal=3.05, thickness=.9,
		product="К–08", job_id=84, phase=IDLE, elapsed=0.0, progress=0.0,
		p=0.0, temp=18.0, jacket=18., risk=0.0, speed=2., feed=2.,
		cold=2., rate=2., mixer=false, receive=false, cooler=false, reason="", stops=0,
		caller=0, answered=false, request=true, repeat_count=0, delivered=0.0}

func pressure_b() -> float:
	if s.phase == POUR:
		return s.progress * 2.8
	if s.phase >= COOL and s.phase <= FINISH:
		return 2.8 * (1.0 - s.delivered / TARGET)
	return 0.0

func phase(id: int) -> void:
	s.phase = id
	s.progress = 0.0
	s.risk = 0.0

func setpoint() -> float:
	# In training the turn is announced at halfway. In production the
	# viscosity creeps up throughout the run, at a rate unique to the order.
	var fraction := (1. if s.progress >= .5 else 0.) if s.tutorial else smoothstep(.08, .95, s.progress)
	return .35 + .9 * s.speed + .35 * (s.feed - 2) + s.thickness * fraction

func pressure_target() -> float:
	return s.pressure_goal

func pressure_tolerance() -> float:
	return .4 if s.tutorial else .20

func cooling_target() -> float:
	return 16.0 - s.cold_goal * 8.0

func cold_setting() -> float:
	return 16.0 - s.cold * 8.0

func cold_tolerance() -> float:
	return 2. if s.tutorial else 1.

func tick(dt: float) -> void:
	if s.phase == IDLE or s.phase >= WON:
		return
	s.elapsed += dt
	if s.elapsed >= s.duration:
		s.elapsed = s.duration
		s.mixer = false
		s.cooler = false
		s.reason = "Время заказа истекло"
		phase(LOST)
		return
	match s.phase:
		MIX:
			s.p = move_toward(s.p, setpoint() if s.mixer else .4, dt * 1.65)
			if s.mixer and absf(s.p - pressure_target()) <= pressure_tolerance() + .000001:
				s.progress += dt / 14.0
			if s.progress >= 1.0:
				s.mixer = false
				phase(SAMPLE)
		POUR:
			s.progress += dt / 5.0
			s.p = maxf(0.0, 3.0 * (1.0 - s.progress))
			if s.progress >= 1.0:
				s.p = 0.0
				s.receive = false
				phase(COOL)
		COOL:
			var target: float = cold_setting() if s.cooler else 24.0
			# The jacket keeps cooling for a moment even after backing off the dial.
			s.jacket = target if s.tutorial else lerpf(s.jacket, target, 1. - exp(-dt * 1.2))
			s.temp = move_toward(s.temp, s.jacket, 4.0 * dt)
			if s.cooler and absf(s.temp - cooling_target()) <= cold_tolerance() + .000001:
				s.progress += dt / 6.0
			else:
				s.progress = 0.0
			if s.progress >= 1.0:
				phase(LAB)
		FINISH:
			s.delivered = minf(TARGET, s.delivered + dt * s.rate * 1.5)
			s.progress = s.delivered / TARGET
			if s.delivered >= TARGET:
				s.cooler = false
				phase(WON)
	if (s.phase == MIX and s.p > 4.25 and s.mixer) or (s.phase == COOL and s.temp < cooling_target()-7. and s.cooler):
		s.risk += dt
		if s.risk >= 7.0:
			s.reason = "R–01   /   Срыв по давлению" if s.phase == MIX else "R–02   /   Партия замёрзла"
			s.cooler = false
			s.mixer = false
			phase(LOST)
	else:
		s.risk = maxf(0.0, s.risk - dt * 2.0)

func goal() -> Array:
	match s.phase:
		IDLE: return ["KT01.load","Пуск смены    •    «Загрузка» у красного R–01"]
		MIX:
			if not s.mixer: return ["KT01.mixer","Включите мешалку"]
			if setpoint() > 3.45:
				if setpoint()-.90 < 2.65: return ["KT01.feed","Убавьте подачу до 2,65–3,45 бар"]
				return ["KT01.speed","Смесь густеет! Убавьте обороты"] if s.progress>=.5 else ["KT01.speed","Снизьте обороты. Цель 2,65–3,45 бар"]
			if setpoint()<2.65:
				if setpoint()+.90>3.45: return ["KT01.feed","Прибавьте подачу до 2,65–3,45 бар"]
				return ["KT01.speed","Поднимите обороты до 2,65–3,45 бар"]
			return ["KT01.speed","Держите 2,65–3,45 бар. Следите за стрелкой"]
		SAMPLE:
			if not s.request: return ["KT04.request","Запросите пробу на КТ–04"]
			return ["KT01.sample","Нажмите «Проба» для передачи на КТ–04"]
		CHECK: return ["KT04.compare","Наверху у щита «Первый контур» нажмите «Сверить»"]
		PERMIT: return ["KT04.approve","Нажмите «Допустить» для передачи в R–02"]
		READY:
			if not s.receive: return ["KT02.receive","Внизу на бирюзовом R–02 включите «Приём»"]
			return ["KT01.transfer","На R–01 нажмите «В R–02»"]
		POUR:
			if s.cooler: return ["KT02.cold","Идёт передача. Выставьте холод на %d °C" % cooling_target()]
			return ["KT02.cooler","Идёт передача. Включите охлаждение R–02"]
		COOL:
			if not s.cooler: return ["KT02.cooler","Включите охлаждение R–02"]
			if absf(cold_setting() - cooling_target()) > cold_tolerance(): return ["KT02.cold","Настройте холод на %d °C" % cooling_target()]
			return ["KT02.cold","Удерживайте от %d до %d °C шесть секунд" % [cooling_target()-2,cooling_target()+2]]
		LAB: return ["KT02.inspect","Отправьте результат в ОТК"]
		QC: return ["KT06.check","Наверху у щита «Второй контур» нажмите «Проверка»"]
		RELEASE: return ["KT06.allow","Нажмите «Выпуск» для разрешения розлива"]
		OUT: return ["KT02.out","Внизу на R–02 нажмите «На розлив»"]
		FINISH: return ["KT02.rate","Идёт выдача. Регулятор «Выпуск» меняет темп"]
		WON: return ["","20 л передано на розлив"]
	return ["",s.reason]

func _call(side: int, cancel: bool) -> String:
	if cancel:
		s.caller = 0
		s.answered = false
		return "Связь сброшена"
	if s.caller == 0:
		s.caller = side
		return "Вызов отправлен на соседний пост"
	if s.caller != side:
		s.answered = true
	return "Вызов принят" if s.answered else "Ожидаем ответ с другой стороны стекла"

func adjust(key: String, delta: float) -> String:
	if not key in DIALS or not is_finite(delta):
		return "Нет такого регулятора"
	if s.phase >= WON or (key.begins_with("KT01") and s.phase > MIX) or (key=="KT02.cold" and s.phase > COOL):
		return "Настройка зафиксирована"
	var field := key.get_slice(".",1)
	s[field] = clampf(s[field] + delta, 1., 5.)
	return "%.2f / 5" % s[field]

func command(key: String, delta: int = 1) -> String:
	if key in ["GL1.call","GL1.cancel","GL2.call","GL2.cancel"]:
		return _call(1 if key.begins_with("GL1") else 2, key.ends_with("cancel"))
	if s.phase >= WON:
		return "Заказ завершён"
	if key in DIALS:
		return adjust(key,signi(delta))
	match key:
		"KT01.load" when s.phase == IDLE:
			phase(MIX)
			return "Смена началась. Обед пока под вопросом"
		"KT01.mixer" when s.phase == MIX:
			s.mixer = not s.mixer
			return "Мешалка включена" if s.mixer else "Мешалка остановлена"
		"KT01.stop" when s.phase in [MIX,POUR]:
			if s.phase == POUR:
				s.p = 3.0
				phase(READY)
			s.mixer = false
			s.risk = 0.0
			s.stops += 1
			return "Останов R–01. Партия сохранена"
		"KT04.request" when s.phase <= SAMPLE:
			s.request = true
			return "Проба запрошена у R–01"
		"KT01.sample" when s.phase == SAMPLE and s.request:
			phase(CHECK)
			return "Проба у диспетчера первого контура"
		"KT04.compare" when s.phase == CHECK:
			phase(PERMIT)
			return "Проба в норме  /  "+s.product
		"KT04.approve" when s.phase == PERMIT:
			phase(READY)
			return "Допуск выдан"
		"KT04.hold" when s.phase in [CHECK,PERMIT,READY]:
			s.repeat_count += 1
			s.request = false
			phase(SAMPLE)
			return "Запросите новую пробу"
		"KT02.receive" when s.phase <= READY:
			s.receive = not s.receive
			return "Приём открыт" if s.receive else "Приём закрыт"
		"KT01.transfer" when s.phase == READY and s.receive:
			phase(POUR)
			return "Начат перелив"
		"KT02.cooler" when s.phase <= COOL:
			s.cooler = not s.cooler
			return "Холод включён" if s.cooler else "Холод отключён"
		"KT02.stop" when s.phase >= POUR:
			if s.phase == POUR:
				s.p = 3.0
				phase(READY)
			elif s.phase == FINISH:
				phase(OUT)
			elif s.phase >= COOL:
				phase(COOL)
			s.cooler = false
			s.receive = false
			s.stops += 1
			return "Останов R–02. Подача закрыта"
		"KT02.inspect" when s.phase == LAB:
			phase(QC)
			return "Данные у диспетчера второго контура"
		"KT06.read":
			return "R–02   ·   %.1f °C   /   %.1f бар" % [s.temp,pressure_b()]
		"KT06.check" when s.phase == QC:
			phase(RELEASE)
			return "Партия %03d прошла контроль" % s.job_id
		"KT06.retry" when s.phase in [QC,RELEASE,OUT]:
			phase(COOL)
			s.repeat_count += 1
			return "Повторите стабилизацию"
		"KT06.allow" when s.phase == RELEASE:
			phase(OUT)
			return "Выпуск разрешён"
		"KT02.out" when s.phase == OUT:
			phase(FINISH)
			return "Клапан выпуска открыт"
	return "Сначала выполните текущий этап"
