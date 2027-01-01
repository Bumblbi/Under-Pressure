extends "res://shift_hud.gd"
const Prod := preload("res://production.gd")
const NIGHT := Color("0b191df5")
const SOFT := Color("abc6c3")
const RULE := Color("365052")
const PAPER := Color("f5ead1")
const PRINT := Color("182e31")
const STAMP := Color("a44330")
const POST := ["ПРИЁМКА", "ЛАБОРАТОРИЯ"]
var bold: FontVariation

func _ready() -> void:
	bold = FontVariation.new()
	bold.base_font = font
	bold.variation_embolden = .75

func _text(at: Vector2, line: String, px: int, color: Color=TEXT) -> void:
	draw_string(bold,at,line,0,-1,px,color)

func _box(p: Vector2, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(p,Vector2(w,h)),c)

func _mark(p: Vector2, h: float, c: Color) -> void:
	for i in 3:
		var b := p+Vector2(i*.42*h,0)
		draw_colored_polygon(PackedVector2Array([b+Vector2(.23*h,0),b+Vector2(.52*h,0),b+Vector2(.29*h,h),b+Vector2(0,h)]),c)

func _scale() -> float:
	return maxf(.1,minf(size.x/1420.,size.y/800.))

func option(mouse: Vector2) -> int:
	var p := mouse/_scale()-Vector2(60.,size.y/_scale()*.5-330)
	for i in 3:
		if Rect2(0,315+i*74,408,62).has_point(p): return i
	return -1

func _menu(screen: Vector2) -> void:
	var main := source.get_parent() as Node
	var start := screen.y*.5-330
	_box(Vector2.ZERO,screen.x,screen.y,Color("06151924"))
	_box(Vector2.ZERO,528,screen.y,Color("09191cf7"))
	_box(Vector2(526,0),2,screen.y,Color("b1cdc430"))
	var p := Vector2(60,start)
	_mark(p+Vector2(0,5),29,YELLOW)
	_text(p+Vector2(53,28),"СПЕКТР    /    12",21)
	_print(p+Vector2(350,26),ProjectSettings.get_setting("application/config/version"),16,SOFT)
	_box(p+Vector2(0,59),408,1,RULE)
	_print(p+Vector2(0,110),"Ц Е Х    С И Н Т Е З А",16,MINT)
	_text(p+Vector2(-3,183),"Химический хаос",45)
	_print(p+Vector2(0,230),"Найдите рецепт, сверьте серию сырья",20)
	_print(p+Vector2(0,260),"и сдайте три партии до конца смены.",20)
	var hover := option(get_viewport().get_mouse_position())
	for i in 3:
		var at := p+Vector2(0,315+i*74)
		var selected := hover==i
		var bg := MINT if selected else (YELLOW if i==0 else Color("203539"))
		var fg := NIGHT if selected or i==0 else TEXT
		_box(at,408,62,bg)
		_text(at+Vector2(18,39),["Начать смену","Обучение 084","Свободный обход"][i],21,fg)
		_print(at+Vector2(319 if i==0 else 373,38),["ENTER","T","H"][i],16,fg)
	_box(p+Vector2(0,560),408,1,RULE)
	_print(p+Vector2(0,598),"На счету",18,SOFT)
	_text(p+Vector2(102,598),"%d кр." % main.balance,20,YELLOW)
	_print(p+Vector2(0,647),"Q   Выход",16,SOFT)
	_print(p+Vector2(94,647),"F4   Звук  %d%%" % source.sound.level,16,SOFT)
	if source.sound.level>0: _print(p+Vector2(94,669),"F5   Выключить",15,SOFT)
	_print(p+Vector2(252,647),"15 мин   /   1 игрок",16,SOFT)
	if main.discovery: _text(p+Vector2(245,598),"Эфир открыт",17,MINT)

func _doses(p: Vector2, ids: Array, slots: int=3) -> void:
	for i in slots:
		var a := p+Vector2(i*91,0)
		if i>=ids.size():
			_box(a,84,29,Color("293f41"))
			_print(a+Vector2(35,21),"·",18,SOFT)
			continue
		var id: int = ids[i]
		var col: Color = Prod.COLORS[id]
		_box(a,84,29,col.darkened(.73))
		_box(a,4,29,col)
		_text(a+Vector2(18,21),Prod.CODES[id],16,col)

func _sheet(p: Vector2, s: Dictionary, index: int) -> void:
	if not s.found[index]:
		_box(p,392,148,Color("13292c"))
		draw_rect(Rect2(p,Vector2(392,148)),RULE,false,2.)
		_text(p+Vector2(24,38),POST[index],18,SOFT)
		_print(p+Vector2(24,84),"Лист ещё не найден",21)
		var place: String = ["Ищите у бочек с сырьём","У телефона на втором этаже"][index]
		_print(p+Vector2(24,117),place,17,SOFT)
		return
	var note: Dictionary = s.papers[index]
	_box(p+Vector2(4,5),392,148,Color("030f12"))
	_box(p+Vector2(2,2),392,148,Color("bfb59c"))
	_box(p,392,148,PAPER)
	for i in 6:
		draw_circle(p+Vector2(10,14+i*24),3.,RULE)
	_box(p+Vector2(22,0),1,148,Color("ce836f"))
	_text(p+Vector2(36,37),POST[index],17,PRINT)
	draw_rect(Rect2(p+Vector2(227,13),Vector2(146,34)),STAMP,false,2.)
	_text(p+Vector2(243,37),"СЕРИЯ  %03d" % note.lot,19,STAMP)
	_box(p+Vector2(23,58),369,1,Color("aeae96"))
	for i in 3:
		var q := p+Vector2(36+i*121,76)
		var id: int = note.recipe[i]
		_box(q,94,51,PRINT)
		_box(q,6,51,Prod.COLORS[id])
		_text(q+Vector2(18,34),Prod.CODES[id],22,Prod.COLORS[id])
		if i<2: _text(q+Vector2(100,33),"›",25,PRINT)

func _paper(mid: Vector2, job: Prod) -> void:
	var s := job.s
	var p := mid-Vector2(436,286)
	_box(Vector2.ZERO,mid.x*2.,mid.y*2.,Color("05151780"))
	_box(p,872,572,Color("08191bfd"))
	_box(p,872,5,YELLOW)
	_mark(p+Vector2(34,28),22,YELLOW)
	_text(p+Vector2(80,47),"НАРЯД   /   %03d" % s.job_id,19)
	_print(p+Vector2(666,47),"Бригада 12   /   20 л",17,SOFT)
	_text(p+Vector2(34,93),s.product,32)
	_text(p+Vector2(736,93),"%d кр." % (s.price+(Prod.RARE_BONUS if s.rare else 0)),24,YELLOW)
	_box(p+Vector2(34,112),804,1,RULE)
	_print(p+Vector2(34,146),"Сверьте серию на листе и на таре. Загружайте порции слева направо.",19)
	for i in 2:
		_sheet(p+Vector2(34+412*i,168),s,i)
	_text(p+Vector2(34,363),"В БАКЕ",16,SOFT)
	_doses(p+Vector2(131,342),s.loads)
	_print(p+Vector2(448,363),"Бочки и дозаторы стоят на приёмке.",18)
	_box(p+Vector2(34,392),804,1,RULE)
	_text(p+Vector2(34,428),"ЗОЛОТОЙ ЭФИР     /     +%d кр." % Prod.RARE_BONUS,17,MINT)
	if job.notebook:
		_doses(p+Vector2(34,451),job.secret)
		_print(p+Vector2(34,510),"Лаборатория выкупит эфир",17)
		_print(p+Vector2(34,536),"вместо заказанной партии.",17)
	else:
		_print(p+Vector2(34,466),"Чтобы узнать секретную формулу,",17)
		_print(p+Vector2(34,493),"нажмите «Вызов» у стекла внутри",17)
		_print(p+Vector2(34,520),"лаборатории на втором этаже.",17)
	_box(p+Vector2(436,416),1,128,RULE)
	_text(p+Vector2(464,428),"Автосброс установлен" if job.insured else "B    Купить автосброс    /    %d кр." % Prod.FUSE_PRICE,18,YELLOW)
	_print(p+Vector2(464,466),"Один раз спасёт при ошибке состава.",17)
	_print(p+Vector2(464,493),"Баланс   %d кр.      Штраф   %d кр." % [job.wallet,s.fine],17)
	var status := "Время смены идёт"
	if source.message_t>0. and ("кредитов" in source.message or "Автосброс" in source.message):
		status = source.message
	_print(p+Vector2(464,533),status,16,SOFT)

func _result(screen: Vector2, job: Prod) -> void:
	var s := job.s
	var ok: bool = s.phase==Batch.WON
	var more: bool = ok and job.number<Prod.JOB_COUNT-1
	var c := MINT if ok else RED
	if not ok and job.reaction in ["boom","void"] and job.age<1.6:
		_tag(Vector2(screen.x*.5,screen.y*.79),s.reason,RED)
		return
	_box(Vector2.ZERO,screen.x,screen.y,Color("05151799"))
	var p := screen*.5-Vector2(324,209)
	_box(p,648,418,NIGHT)
	_box(p,648,5,c)
	_mark(p+Vector2(34,30),23,c)
	_print(p+Vector2(80,49),"СПЕКТР  12      /      РАСЧЁТНЫЙ ЛИСТ",17,SOFT)
	var headline := "Партия принята" if more else "Смена выполнена"
	if not ok: headline = "Вы погибли" if job.dead else "Смена сорвана"
	_text(p+Vector2(32,109),headline,39,c)
	_print(p+Vector2(34,150),"%s    /    20 л    /    +%d кр." % [s.product,s.pay] if ok else s.reason,21)
	_box(p+Vector2(34,178),580,1,RULE)
	var done := job.number+int(ok)
	_print(p+Vector2(34,215),"Сдано    %d / 3       Объём    %d л       Аварии    %d" % [done,20*done,job.incidents],19)
	_print(p+Vector2(34,254),"Заработок    %d кр.       На счету    %d кр." % [job.earned,job.wallet],19,YELLOW)
	var remark := "Отдел кадров объявил вас расходником." if job.dead else "До конца смены   %02d:%02d" % [int((s.duration-s.elapsed)/60.),int(s.duration-s.elapsed)%60]
	if more: remark += "       "+("Автосброс установлен" if job.insured else "B   Автосброс  ·  %d кр." % Prod.FUSE_PRICE)
	_print(p+Vector2(34,299),remark,17,SOFT)
	_box(p+Vector2(34,333),580,1,RULE)
	_text(p+Vector2(34,383),"ENTER    Следующий заказ" if more else "R    Новая смена",20,MINT)
	_print(p+Vector2(492,383),"M    В меню",18)

func _draw() -> void:
	if size.x<250 or size.y<200: return
	var k := _scale()
	var screen := size/k
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*k)
	if source.get_parent().board:
		_menu(screen)
		return
	var job := source.job as Prod
	if not job:
		super._draw()
		return
	if job.s.phase>=Batch.WON:
		_result(screen,job)
		return
	_active(screen,k,job)

func _active(screen: Vector2, k: float, job: Prod) -> void:
	var s := job.s
	var mid := screen*.5
	var goal := job.goal()
	var warning: bool = job.danger() or s.risk>0.
	var tint := RED if warning else (YELLOW if not s.rare else MINT)
	var viewing: bool = not warning and Input.is_action_pressed(&"order")
	if viewing: _paper(mid,job)
	var t := ceili(s.duration-s.elapsed)
	var clock := Vector2(screen.x-224,22)
	_card(clock,202,86,MINT if t>60 else RED)
	_print(clock+Vector2(18,34),"СМЕНА",15,SOFT)
	_text(clock+Vector2(99,35),"%02d:%02d" % [t/60,t%60],23)
	_print(clock+Vector2(18,67),"Авария" if warning else "TAB    Наряд",16,SOFT if warning else MINT)
	if job.insured: _text(clock+Vector2(148,68),"АВТ",15,YELLOW)
	var hp := Vector2(22,screen.y-62)
	var condition := RED if job.health<35. else (MINT if job.protected else TEXT)
	_card(hp,288,40,condition)
	_text(hp+Vector2(15,27),"+  %d%%" % ceili(job.health),17,condition)
	var mask := "G   Снять маску" if job.protected else "G   Надеть маску"
	if viewing: mask = "В маске" if job.protected else "Без маски"
	_print(hp+Vector2(105,27),mask,16,condition)
	var spill_hint: String = source.spills.hint()
	if viewing:
		if not spill_hint.is_empty(): _tag(Vector2(mid.x,screen.y-46),"Рядом разлив    •    Отпустите Tab",RED)
		return
	var p := Vector2(22,82 if source.get_parent().stats.visible else 22)
	var loading: bool = s.phase==Batch.IDLE or s.phase==Batch.MIX and not s.committed
	var measured: bool = not loading and not job.danger() and s.phase in [Batch.MIX,Batch.COOL]
	var title := "%02d / %02d     %s    •    %s" % [job.number+1,Prod.JOB_COUNT,String(s.product).to_upper(),"ЗАГРУЗКА" if loading else Batch.STEPS[s.phase]]
	var w := maxf(418.,maxf(font.get_string_size(title,0,-1,17).x,font.get_string_size(goal[1],0,-1,18).x)+44.)
	var h := 146. if measured else (128. if loading else 86.)
	_card(p,w,h,tint)
	_text(p+Vector2(18,29),title,17,tint)
	_print(p+Vector2(18,62),goal[1],18)
	if loading:
		_print(p+Vector2(18,102),"В баке",16,SOFT)
		_doses(p+Vector2(116,81),s.loads)
	elif not job.danger() and s.phase in [Batch.MIX,Batch.POUR,Batch.COOL,Batch.FINISH]:
		if measured: _meter(p+Vector2(18,80),w-36.)
		_box(p+Vector2(4,h-4),(w-4)*s.progress,4,MINT)
	if warning:
		var left := job.hazard_left() if job.danger() else 7.-float(s.risk)
		var what: String = Prod.HAZARDS[job.reaction][0]+"   /   СТОП" if job.danger() else ("Убавьте обороты" if s.phase==Batch.MIX else "Убавьте холод")
		_tag(Vector2(mid.x,254),"%s     •     %.1f с" % [what,left],RED)
		_box(Vector2(0,0),screen.x,6,RED)
	if source.paper<0 and source.stock<0: _direction(goal[0],k)
	draw_circle(mid,5.,INK)
	draw_circle(mid,2.6,TEXT)
	var key: String = source.aimed if source.drag_key.is_empty() else source.drag_key
	var prompt := ""
	var col := MINT
	if source.paper>=0:
		prompt = "E    Взять лист    /    "+POST[source.paper]
		col = YELLOW
	elif source.stock>=0:
		col = Prod.COLORS[source.stock]
		prompt = "E    "+("Набрать   " if s.held<0 else "Заменить на   ")+Prod.CODES[source.stock]
		if source.stock==s.held: prompt = Prod.CODES[source.stock]+"   /   Уже в руках"
		prompt += "    •    СЕРИЯ  %03d" % s.lot
	elif key!="":
		var b: Array = Keys[key]
		prompt = "E    "+b[2]
		if b[1]=="dial":
			if job.danger():
				prompt = "Авария    /    Нажмите «Стоп»"
				col = RED
			else:
				_dial(mid,key)
				prompt = ""
		if b[1]=="lamp": prompt = b[2]+"    /    ИНДИКАТОР"
		if key=="KT01.stop" and loading and s.loads.size()>0: prompt = "E    Слить последнюю порцию"
		if key=="KT01.load" and s.held>=0: prompt = "E    Залить   "+Prod.CODES[s.held]
		if key=="GL2.call": prompt = "E    Вызов лаборатории"
	if prompt!="" or key in Batch.DIALS:
		draw_arc(mid,10,0,TAU,32,col,2.,true)
	if prompt!="":
		_tag(Vector2(mid.x,screen.y-164) if source.paper>=0 else mid+Vector2(0,59),prompt,col)
	if s.held>=0:
		_tag(Vector2(screen.x-168,screen.y-42),"В руках    "+Prod.CODES[s.held]+"    •    Q   Бросить",Prod.COLORS[s.held])
	if not spill_hint.is_empty():
		_tag(Vector2(mid.x,screen.y-42),spill_hint,RED)
	elif loading and s.loads.size()>0:
		_tag(Vector2(mid.x,screen.y-42),"До запуска «Стоп» убирает последнюю порцию",SOFT)
	if job.notice_t>0.:
		_tag(Vector2(mid.x,screen.y-100),job.notice,YELLOW)
	elif source.message_t>0. and not (key in Batch.DIALS and source.message.ends_with(" / 5")):
		_tag(Vector2(mid.x,screen.y-100),source.message,TEXT)
