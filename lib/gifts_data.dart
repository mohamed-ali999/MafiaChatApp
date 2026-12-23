const List<Map<String, dynamic>> kGifts = [
  {"key": "heart", "name": "قلب", "emoji": "❤️", "cost": 100, "cat": "love"},
  {"key": "kiss", "name": "بوسة", "emoji": "💋", "cost": 150, "cat": "love"},
  {"key": "rose", "name": "وردة", "emoji": "🌹", "cost": 250, "cat": "love"},
  {"key": "loveletter", "name": "جواب حب", "emoji": "💌", "cost": 400, "cat": "love"},
  {"key": "cupid", "name": "كيوبيد", "emoji": "🏹", "cost": 700, "cat": "love"},
  {"key": "ring", "name": "خاتم", "emoji": "💍", "cost": 1500, "cat": "love"},
  {"key": "puppy", "name": "جرو", "emoji": "🐶", "cost": 180, "cat": "animals"},
  {"key": "kitten", "name": "قطة", "emoji": "🐱", "cost": 200, "cat": "animals"},
  {"key": "bunny", "name": "أرنب", "emoji": "🐰", "cost": 240, "cat": "animals"},
  {"key": "panda", "name": "باندا", "emoji": "🐼", "cost": 320, "cat": "animals"},
  {"key": "butterfly", "name": "فراشة", "emoji": "🦋", "cost": 260, "cat": "animals"},
  {"key": "unicorn", "name": "يونيكورن", "emoji": "🦄", "cost": 900, "cat": "animals"},
  {"key": "bear", "name": "دبدوب", "emoji": "🧸", "cost": 1000, "cat": "animals"},
  {"key": "dragon", "name": "تنين", "emoji": "🐉", "cost": 2600, "cat": "animals"},
  {"key": "candy", "name": "بونبون", "emoji": "🍬", "cost": 60, "cat": "food"},
  {"key": "cookie", "name": "بسكوتة", "emoji": "🍪", "cost": 85, "cat": "food"},
  {"key": "coffee", "name": "قهوة", "emoji": "☕", "cost": 95, "cat": "food"},
  {"key": "icecream", "name": "آيس كريم", "emoji": "🍦", "cost": 120, "cat": "food"},
  {"key": "pizza", "name": "بيتزا", "emoji": "🍕", "cost": 150, "cat": "food"},
  {"key": "cake", "name": "تورتة", "emoji": "🎂", "cost": 500, "cat": "food"},
  {"key": "star", "name": "نجمة", "emoji": "⭐", "cost": 130, "cat": "cosmos"},
  {"key": "moon", "name": "قمر", "emoji": "🌙", "cost": 175, "cat": "cosmos"},
  {"key": "sun", "name": "شمس", "emoji": "☀️", "cost": 260, "cat": "cosmos"},
  {"key": "comet", "name": "شهاب", "emoji": "☄️", "cost": 750, "cat": "cosmos"},
  {"key": "planet", "name": "كوكب", "emoji": "🪐", "cost": 1200, "cat": "cosmos"},
  {"key": "galaxy", "name": "مجرة", "emoji": "🌌", "cost": 1900, "cat": "cosmos"},
  {"key": "balloon", "name": "بالونة", "emoji": "🎈", "cost": 90, "cat": "play"},
  {"key": "dice", "name": "زهر", "emoji": "🎲", "cost": 125, "cat": "play"},
  {"key": "gift", "name": "علبة هدية", "emoji": "🎁", "cost": 160, "cat": "play"},
  {"key": "fire", "name": "نار", "emoji": "🔥", "cost": 380, "cat": "play"},
  {"key": "firework", "name": "ألعاب نارية", "emoji": "🎆", "cost": 420, "cat": "play"},
  {"key": "rocket", "name": "صاروخ", "emoji": "🚀", "cost": 20000, "cat": "play"},
  {"key": "car", "name": "عربية", "emoji": "🚗", "cost": 1600, "cat": "fun"},
  {"key": "trophy", "name": "كأس", "emoji": "🏆", "cost": 4000, "cat": "fun"},
  {"key": "crown", "name": "تاج", "emoji": "👑", "cost": 5000, "cat": "fun"},
  {"key": "sportscar", "name": "عربية سباق", "emoji": "🏎️", "cost": 6500, "cat": "fun"},
  {"key": "gem", "name": "ألماسة", "emoji": "💎", "cost": 8000, "cat": "fun"},
  {"key": "jet", "name": "طيارة", "emoji": "✈️", "cost": 9000, "cat": "fun"},
  {"key": "yacht", "name": "يخت", "emoji": "🛥️", "cost": 13000, "cat": "fun"},
  {"key": "castle", "name": "قلعة", "emoji": "🏰", "cost": 30000, "cat": "fun"},
  {"key": "poop", "name": "كاكا", "emoji": "💩", "cost": 65, "cat": "fun"},
  {"key": "clown", "name": "مهرج", "emoji": "🤡", "cost": 70, "cat": "fun"},
  {"key": "banana", "name": "موزة", "emoji": "🍌", "cost": 75, "cat": "fun"},
  {"key": "ghost", "name": "شبح", "emoji": "👻", "cost": 88, "cat": "fun"},
  {"key": "alien", "name": "فضائي", "emoji": "👽", "cost": 100, "cat": "fun"},
  {"key": "skull", "name": "جمجمة", "emoji": "💀", "cost": 320, "cat": "fun"},
  {"key": "clover", "name": "برسيم", "emoji": "🍀", "cost": 145, "cat": "season"},
  {"key": "pumpkin", "name": "قرعة", "emoji": "🎃", "cost": 210, "cat": "season"},
  {"key": "lantern", "name": "فانوس", "emoji": "🏮", "cost": 220, "cat": "season"},
  {"key": "firecracker", "name": "بمبة", "emoji": "🧨", "cost": 240, "cat": "season"},
  {"key": "snowman", "name": "رجل تلج", "emoji": "⛄", "cost": 250, "cat": "season"},
  {"key": "lion", "name": "أسد", "emoji": "🦁", "cost": 300, "cat": "season"},
  {"key": "ferrari", "name": "فيراري", "emoji": "🏎️", "cost": 100000, "cat": "lux", "goldOnly": true, "goldPrice": 1000},
  {"key": "goldheart", "name": "قلب ذهب", "emoji": "💛", "cost": 250000, "cat": "lux", "goldOnly": true, "goldPrice": 2500},
  {"key": "diamond", "name": "الماس", "emoji": "💎", "cost": 500000, "cat": "lux", "goldOnly": true, "goldPrice": 5000},
  {"key": "treasure", "name": "كنز", "emoji": "🪙", "cost": 1000000, "cat": "lux", "goldOnly": true, "goldPrice": 10000},
  {"key": "palace", "name": "قصر", "emoji": "🏰", "cost": 2500000, "cat": "lux", "goldOnly": true, "goldPrice": 25000},
  {"key": "palestine", "name": "علم فلسطين", "emoji": "🇵🇸", "cost": 10000000, "cat": "lux", "goldOnly": true, "goldPrice": 100000},
];

/// سعر الهدية بالذهب — نفس قاعدة الموقع: goldPrice لو موجودة، وإلا سعر النقاط ÷ 100.
int goldOf(Map<String, dynamic> g) {
  final gp = g['goldPrice'];
  if (gp is num && gp > 0) return gp.floor();
  final c = g['cost'];
  final cost = c is num ? c.toInt() : 0;
  final v = (cost / 100).ceil();
  return v < 1 ? 1 : v;
}

bool goldOnly(Map<String, dynamic> g) => g['goldOnly'] == true;
