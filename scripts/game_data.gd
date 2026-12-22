extends RefCounted
class_name GameData

const SAVE_PATH := "user://potato_hall_save.json"

const TOOLS := [
	{"name": "Ржавая ложка", "short": "Ложка", "price": 0, "radius": 0.14, "mult": 1.0, "color": Color(0.55, 0.36, 0.25), "handle": Color(0.42, 0.30, 0.22), "len": 0.19, "width": 0.045},
	{"name": "Тупой ножик", "short": "Ножик", "price": 65, "radius": 0.19, "mult": 1.15, "color": Color(0.68, 0.70, 0.72), "handle": Color(0.38, 0.23, 0.13), "len": 0.21, "width": 0.028},
	{"name": "Овощечистка", "short": "Чистка", "price": 180, "radius": 0.24, "mult": 1.35, "color": Color(0.84, 0.87, 0.90), "handle": Color(0.82, 0.24, 0.18), "len": 0.19, "width": 0.068},
	{"name": "Поварской нож", "short": "Повар.", "price": 420, "radius": 0.29, "mult": 1.6, "color": Color(0.88, 0.92, 0.96), "handle": Color(0.14, 0.14, 0.16), "len": 0.25, "width": 0.044},
	{"name": "Керамика", "short": "Керам.", "price": 950, "radius": 0.35, "mult": 2.0, "color": Color(0.95, 0.96, 0.98), "handle": Color(0.18, 0.45, 0.72), "len": 0.24, "width": 0.042},
	{"name": "Титан-слайсер", "short": "Титан", "price": 2100, "radius": 0.42, "mult": 2.5, "color": Color(0.62, 0.74, 0.86), "handle": Color(0.16, 0.20, 0.24), "len": 0.26, "width": 0.048},
	{"name": "Золотой резак", "short": "Золото", "price": 4800, "radius": 0.50, "mult": 3.3, "color": Color(0.98, 0.82, 0.24), "handle": Color(0.32, 0.08, 0.08), "len": 0.28, "width": 0.052},
]

const CARRIERS := [
	{"name": "Руки (без ведра)", "short": "Руки", "cap": 5, "price": 0, "kind": "hands", "color": Color(0.90, 0.72, 0.56)},
	{"name": "Маленькое ведро", "short": "Ведро S", "cap": 10, "price": 90, "kind": "bucket", "color": Color(0.24, 0.46, 0.78)},
	{"name": "Большое ведро", "short": "Ведро L", "cap": 18, "price": 260, "kind": "bucket", "color": Color(0.76, 0.22, 0.20)},
	{"name": "Оцинкованный таз", "short": "Таз", "cap": 28, "price": 680, "kind": "tub", "color": Color(0.70, 0.74, 0.78)},
	{"name": "Садовая тележка", "short": "Телега", "cap": 45, "price": 1600, "kind": "cart", "color": Color(0.28, 0.58, 0.34)},
]

const VARIETIES := [
	{"name": "Кормовая", "price": 0, "value": 10, "skin": Color(0.62, 0.46, 0.28), "flesh": Color(0.96, 0.89, 0.60)},
	{"name": "Деревенская", "price": 140, "value": 17, "skin": Color(0.66, 0.44, 0.24), "flesh": Color(0.98, 0.90, 0.58)},
	{"name": "Белая отборная", "price": 380, "value": 28, "skin": Color(0.78, 0.66, 0.45), "flesh": Color(0.99, 0.96, 0.80)},
	{"name": "Розовая «Гала»", "price": 950, "value": 45, "skin": Color(0.72, 0.34, 0.30), "flesh": Color(0.98, 0.90, 0.62)},
	{"name": "Золотой клубень", "price": 2400, "value": 75, "skin": Color(0.86, 0.68, 0.20), "flesh": Color(1.00, 0.92, 0.46)},
]

const HELPER_PRICES := [320, 750, 1500, 3000]
const PEELER_PRICES := [450, 1000, 2100, 4200]
const SELLER_PRICES := [600, 1300, 2700]
const BOOTS_PRICES := [120, 280, 620, 1350]
const COMPOTE_PRICE := 35
const HEAP_TOTAL := 100000

const WATCHER_PHRASES := [
	"Сними часы",
	"Не шали без меня",
]

const EVENTS := [
	{"id": "golden", "title": "ЗОЛОТОЙ УРОЖАЙ", "desc": "Продажа картошки x2!", "duration": 36.0, "color": Color(0.96, 0.78, 0.22)},
	{"id": "rain", "title": "ЛИВЕНЬ НА ДВОРЕ", "desc": "Сырая дороже (+50% к продаже)", "duration": 38.0, "color": Color(0.45, 0.72, 0.98)},
	{"id": "inspection", "title": "ПРОВЕРКА ЗАЛА", "desc": "Сдай 6 чищеных за бонус +260 ₽!", "duration": 45.0, "color": Color(0.95, 0.46, 0.24)},
	{"id": "discount", "title": "СКИДКА В СТОЛОВОЙ", "desc": "-25% на все улучшения!", "duration": 35.0, "color": Color(0.38, 0.88, 0.52)},
	{"id": "watcher", "title": "ВИЗИТ НАБЛЮДАТЕЛЯ", "desc": "В углу стало неспокойно...", "duration": 22.0, "color": Color(0.86, 0.24, 0.28)},
]

static func default_state() -> Dictionary:
	return {
		"money": 0,
		"total_sold": 0,
		"raw": 0,
		"peeled": 0,
		"heap_remaining": HEAP_TOTAL,
		"compote": 1,
		"tool_lv": 0,
		"carrier_lv": 0,
		"variety_lv": 0,
		"helper_lv": 0,
		"peeler_lv": 0,
		"seller_lv": 0,
		"boots_lv": 0,
		"hopper_raw": 0,
		"hopper_peeled": 0,
		"watcher_tts": true,
		"shadows": true,
		"look_sens": 1.0,
	}

static func max_raw(state: Dictionary) -> int:
	return int(CARRIERS[clampi(int(state.get("carrier_lv", 0)), 0, CARRIERS.size() - 1)]["cap"])

static func hopper_cap(state: Dictionary) -> int:
	return 8 + int(state.get("peeler_lv", 0)) * 8 + int(state.get("helper_lv", 0)) * 6

static func sell_price_each(state: Dictionary, active_event: String) -> int:
	var v: Dictionary = VARIETIES[clampi(int(state.get("variety_lv", 0)), 0, VARIETIES.size() - 1)]
	var t: Dictionary = TOOLS[clampi(int(state.get("tool_lv", 0)), 0, TOOLS.size() - 1)]
	var price := float(v["value"]) * float(t["mult"])
	if active_event == "golden":
		price *= 2.0
	elif active_event == "rain":
		price *= 1.5
	return maxi(1, int(round(price)))

static func discount_price(base_price: int, active_event: String) -> int:
	if active_event == "discount":
		return maxi(1, int(round(float(base_price) * 0.75)))
	return base_price

static func move_speed(state: Dictionary, boost_active: bool) -> float:
	var sp := 4.4 + float(state.get("boots_lv", 0)) * 0.65
	if boost_active:
		sp *= 1.55
	return sp

static func save_state(state: Dictionary) -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
		f.close()

static func load_state() -> Dictionary:
	var d := default_state()
	if not FileAccess.file_exists(SAVE_PATH):
		return d
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return d
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in d.keys():
			if parsed.has(k):
				d[k] = parsed[k]
	return d

static func format_int(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		if c > 0 and c % 3 == 0:
			out = " " + out
		out = s[i] + out
		c += 1
	return ("-" + out) if neg else out
