extends "res://batch.gd"

# Fictional colour puzzles. Each lot has its own loading order.
const CODES := ["К-08","М-02","Я-24","Г-13","Л-05","П-42","С-11","Ф-30","Э-09","Ш-77"]
const COLORS := [
	Color("76c6ff"),Color("ff8257"),Color("77edb9"),Color("cf9aff"),Color("f8d066"),
	Color("ff8fba"),Color("91e8f7"),Color("b8ee62"),Color("f6b594"),Color("e0dfd5")
]
# Product, dose proportions, cooling dial, pay, pressure, viscosity gain.
# Avoid triples of a single colour and reserve {0,1,2} for the laboratory.
const JOBS := [
	["Антискрип", [0,0,1], 2.75, 140, 2.95, .75],
	["Лунная эмаль", [0,0,2], 4.25, 175, 3.40, 1.15],
	["Жидкий ластик", [1,1,0], 1.75, 150, 2.80, .90],
	["Сухой дождь", [1,1,2], 3.75, 180, 3.25, 1.25],
	["Мягкий бетон", [2,2,0], 2.25, 160, 3.10, 1.05],
	["Ночной лак", [2,2,1], 3.25, 145, 2.85, .80],
	["Гром в банке", [0,3,7], 2.50, 190, 3.35, 1.30],
	["Тихий звонок", [4,5,6], 4.50, 195, 3.15, 1.15],
	["Запасная тень", [2,8,9], 3.50, 205, 2.75, 1.20],
	["Липкий снег", [3,3,5], 4.25, 185, 3.50, 1.35],
	["Сонный блеск", [4,7,9], 1.50, 210, 3.20, 1.25],
	["Шёлковый лёд", [1,6,8], 3.75, 200, 3.45, 1.40],
]
const JOB_COUNT := 3
const DURATION := 900.
const FUSE_PRICE := 80
const REJECT_COST := 25
const RARE_BONUS := 120
const HAZARDS := {
	"foam":["Пена", 13., "Пена добралась до бухгалтерии"],
	"blast":["Вспышка", 9., "Взрыв R–01"],
	"slime":["Живой образец", 12., "Образец потребовал зарплату"],
	"void":["Сингулярность", 10., "Цех сложился внутрь себя"]
}
var jobs: Array = []
var secret: Array = []
var number := 0
var wallet := 0
var earned := 0
var incidents := 0
var insured := false
var dead := false
var health := 100.
var protected := false
var distance := INF
var reaction := ""
var age := 0.
var notice := ""
var notice_t := 0.
var notebook := false
var discovered := false

func start(credits: int, spare: bool, known: bool) -> void:
	wallet = credits
	insured = spare
	discovered = known
	reset()

func reset() -> void:
	jobs = range(JOBS.size())
	jobs.shuffle()
	secret = [0,1,2]
	secret.shuffle()
	number = 0
	earned = 0
	incidents = 0
	dead = false
	health = 100.
	protected = false
	notebook = false
	_order(0.)

func _order(elapsed: float) -> void:
	super.reset()
	var job: Array = JOBS[jobs[number]]
	var recipe: Array = job[1].duplicate()
	recipe.shuffle()
	# Rotate the same three doses. All orders contain at least two codes,
	# so this always produces a plausible but incorrect sequence.
	var old := recipe.duplicate()
	if randi() % 2:
		old.push_back(old.pop_front())
	else:
		old.push_front(old.pop_back())
	var lot := randi_range(100,999)
	var other := 100 + (lot - 100 + randi_range(1,899)) % 900
	var papers := [{lot=lot,recipe=recipe.duplicate()},{lot=other,recipe=old}]
	papers.shuffle()
	s.merge({tutorial=false, duration=DURATION, elapsed=elapsed, job_id=101+number, product=job[0],
			recipe=recipe, cold_goal=job[2], price=job[3], pressure_goal=job[4], thickness=job[5],
			lot=lot, papers=papers, found=[false,false], held=-1, loads=[], pay=0, fine=0,
			rare=false, committed=false},true)
	reaction = ""
	age = 0.
	notice_t = 0.
	distance = INF

func advance() -> bool:
	if s.phase!=WON or number>=JOB_COUNT-1:
		return false
	number += 1
	_order(s.elapsed)
	return true

func buy() -> String:
	if insured: return "Автосброс уже установлен"
	if wallet<FUSE_PRICE: return "Не хватает кредитов на автосброс"
	wallet -= FUSE_PRICE
	insured = true
	return "Автосброс установлен  /  одно срабатывание"

func equip() -> String:
	if s.phase>=WON: return "Заказ закрыт"
	protected = not protected
	return "Респиратор надет" if protected else "Респиратор снят"

func hurt(amount: float) -> void:
	if s.phase>=WON or amount<=0. or not is_finite(amount):
		return
	health = maxf(0.,health - amount * (.25 if protected else 1.))
	if health<=0.:
		dead = true
		_fatal("Травма на производстве","")

func collect(id: int) -> String:
	if id<0 or id>=CODES.size() or s.phase!=IDLE:
		return "Забор закрыт"
	if s.held==id: return "Эта проба уже в руках"
	var exchange: bool = s.held>=0
	s.held = id
	return ("Проба заменена  /  " if exchange else "Порция набрана  /  ")+CODES[id]

func _valid_prefix() -> int:
	for i in s.loads.size():
		if s.loads[i]!=s.recipe[i]:
			return i
	return s.loads.size()

func remaining() -> Array:
	return s.recipe.slice(_valid_prefix())

func _classify() -> String:
	if s.loads==secret: return "rare"
	if s.loads==s.recipe: return "mix"
	for id: int in s.loads:
		if s.loads.count(id)>=2: return ["foam","blast","slime"][id%3]
	# A drummed laboratory mix in the wrong order always produces a void.
	for id: int in s.loads:
		if id>=3: return ["foam","slime","blast","void"][id%4]
	return "void"

func danger() -> bool:
	return HAZARDS.has(reaction)

func hazard_left() -> float:
	return maxf(0.,HAZARDS[reaction][1]-age) if danger() else 0.

func _reject(text: String, automatic:=false) -> String:
	s.loads.resize(_valid_prefix())
	s.committed = false
	if not automatic: s.fine += REJECT_COST
	s.mixer = false
	s.p = 0.
	s.stops += 1
	phase(IDLE)
	reaction = ""
	age = 0.
	notice = text
	notice_t = 4.
	return text

func adjust(key: String, delta: float) -> String:
	if danger(): return "Срочно нажмите «Стоп» на КТ–01"
	return super.adjust(key,delta)

func command(key: String, delta: int = 1) -> String:
	if s.phase>=WON: return "Заказ закрыт"
	if key=="GL2.call" and not notebook:
		super.command(key,delta)
		notebook = true
		return "Лаборатория  /  секретная формула записана в наряд [Tab]"
	if key=="KT01.load" and s.phase==IDLE:
		if s.held<0: return "Сначала наберите порцию из бочки"
		var id: int = s.held
		s.loads.append(id)
		s.held = -1
		notice_t = 0.
		if s.loads.size()==3:
			phase(MIX)
			return "Три порции в R–01. Решение за вами"
		return "%s   /   Загружено %d из 3" % [CODES[id],s.loads.size()]
	if key=="KT01.stop":
		if danger():
			return _reject("Отсечка  /  −%d кр.   •   В баке осталось %d из 3" % [REJECT_COST,_valid_prefix()])
		if (s.phase==IDLE or s.phase==MIX and not s.committed) and not s.loads.is_empty():
			var last: int = s.loads.pop_back()
			phase(IDLE)
			return "Слита последняя порция  /  "+CODES[last]
	if danger(): return "Срочно нажмите «Стоп» на КТ–01"
	if key=="KT01.mixer" and s.phase==MIX and not s.committed:
		s.committed = true
		reaction = _classify()
		age = 0.
		if danger():
			incidents += 1
			s.mixer = true
			return {"foam":"Пена на полу. Осторожно, скользко!", "blast":"Уходите от R–01 или жмите «Стоп»!",
				"slime":"У вашей смеси появились глаза", "void":"Просьба не кормить сингулярность"}[reaction]
		if reaction=="rare":
			s.rare = true
			s.product = "Золотой эфир"
			s.cold_goal = 3.
			s.pressure_goal = 3.05
			s.thickness = 1.15
			discovered = true
			s.mixer = true
			return "Открытие! Лаборатория выкупит партию"
	return super.command(key,delta)

func _fatal(reason: String, effect: String) -> void:
	if dead: health = 0.
	s.reason = reason
	s.mixer = false
	s.cooler = false
	s.held = -1
	phase(LOST)
	reaction = effect
	age = 0.

func _consequence() -> void:
	if insured:
		insured = false
		_reject("Автосброс спас партию. Защита израсходована",true)
		return
	var why: String = HAZARDS[reaction][2]
	if reaction in ["foam","slime"]:
		_reject(why+"  /  мойка −%d" % (2*REJECT_COST))
		s.fine += REJECT_COST
		s.loads.clear()
		return
	dead = distance<7.
	_fatal(why, "boom" if reaction=="blast" else "void")

func tick(dt: float) -> void:
	age += dt
	notice_t = maxf(0.,notice_t-dt)
	if s.phase>=WON: return
	if s.phase==IDLE or danger():
		s.elapsed = minf(s.duration,s.elapsed+dt)
		if s.elapsed>=s.duration:
			_fatal("Смена окончена. Время вышло","")
		elif danger():
			s.p = minf(6.,s.p+dt*1.65)
			if hazard_left()<=0.: _consequence()
		return
	var before: int = s.phase
	super.tick(dt)
	if s.phase==LOST:
		if before==MIX and s.elapsed<s.duration:
			dead = distance<7.
			_fatal("Превышено давление в R–01","boom")
		else:
			reaction = ""
	elif s.phase==WON:
		s.pay = maxi(0,s.price+(RARE_BONUS if s.rare else 0)-s.fine)
		wallet += s.pay
		earned += s.pay
	elif s.phase!=MIX or not s.mixer:
		reaction = ""
	elif reaction.is_empty():
		reaction = "rare" if s.rare else "mix"
		age = 0.

func goal() -> Array:
	if danger(): return ["KT01.stop","Нажмите «Стоп» на красном КТ–01"]
	if s.phase==IDLE:
		if s.held>=0: return ["KT01.load","Отнесите %s на «Загрузку» у R–01" % CODES[s.held]]
		if not s.found.has(true):
			return ["stock","Найдите лист в приёмке или лаборатории"]
		return ["stock","Сверьте серию и возьмите порцию на приёмке"]
	if s.phase==MIX and not s.committed:
		return ["KT01.mixer","Состав загружен. Включите мешалку"]
	if s.phase==MIX and s.mixer:
		return ["KT01.speed","Смесь густеет. Удерживайте давление"]
	if s.phase in [POUR,COOL] and s.cooler:
		return ["KT02.cold","Держите температуру в допуске шесть секунд"]
	return super.goal()
