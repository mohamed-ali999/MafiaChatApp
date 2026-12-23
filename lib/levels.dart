/// نظام المستويات — نفس حساب الموقع بالحرف.
/// الموقع: LV_XP(L)=40*L*(L-1)، والمستوى بيطلع من الـxp.
library;

int lvXp(int l) => 40 * l * (l - 1);

int lvlOf(int xp) {
  var l = 1;
  final x = xp < 0 ? 0 : xp;
  while (lvXp(l + 1) <= x && l < 99) {
    l++;
  }
  return l;
}

class LevelInfo {
  const LevelInfo({
    required this.xp,
    required this.lvl,
    required this.base,
    required this.next,
    required this.need,
    required this.got,
    required this.remain,
    required this.pct,
  });
  final int xp;
  final int lvl;
  final int base;
  final int next;
  final int need;
  final int got;
  final int remain;
  final int pct;
}

LevelInfo levelInfo(int xp) {
  final x = xp < 0 ? 0 : xp;
  final lvl = lvlOf(x);
  final base = lvXp(lvl);
  final next = lvXp(lvl + 1);
  final need = next - base < 1 ? 1 : next - base;
  final got = x - base < 0 ? 0 : x - base;
  final pct = ((got / need) * 100).round().clamp(0, 100);
  return LevelInfo(
    xp: x,
    lvl: lvl,
    base: base,
    next: next,
    need: need,
    got: got,
    remain: next - x < 0 ? 0 : next - x,
    pct: pct,
  );
}

/// ألقاب الموقع حسب المستوى (أعلى لقب وصل له العضو).
String titleOfLevel(int lvl) {
  if (lvl >= 30) return 'مافيا';
  if (lvl >= 20) return 'أسطورة';
  if (lvl >= 10) return 'نجم الغرفة';
  if (lvl >= 6) return 'نشيط';
  if (lvl >= 3) return 'متفاعل';
  return 'عضو جديد';
}

/// نقاط الخبرة اللي الموقع بيديها لكل فعل.
const int xpMsg = 3;
const int xpGift = 12;
const int xpPoll = 2;
const int xpPost = 8;
const int xpQuiz = 25;
