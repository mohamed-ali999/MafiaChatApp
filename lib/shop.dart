import 'dart:async';

import 'package:flutter/material.dart';

import 'main.dart' show db, kCard, kCard2, kBg, kAccent, kText, kMuted, s, i, nowMs, friendlyAuth, Avatar, RectLogger;
import 'levels.dart';

/// إطارات الموقع بالحرف: نفس الأسماء والأسعار ونفس الشكل.
class ShopItem {
  const ShopItem(this.id, this.name, this.cost, {this.anim = false, this.owess = false});
  final String id;
  final String name;
  final int cost;
  final bool anim;
  final bool owess;
}

const List<ShopItem> kFrames = [
  ShopItem('', 'بدون إطار', 0),
  ShopItem('f1', 'بنفسجي', 500),
  ShopItem('f2', 'ذهبي', 1200),
  ShopItem('f3', 'ناري', 2000),
  ShopItem('f4', 'نيون', 3000),
  ShopItem('f5', 'ملكي', 6000),
  ShopItem('fa1', 'قوس قزح متحرك', 5000, anim: true),
  ShopItem('fa2', 'توهج نابض', 5000, anim: true),
  ShopItem('fa3', 'لهب', 5000, anim: true),
  ShopItem('fa4', 'نيون متحرك', 5000, anim: true),
  ShopItem('fa5', 'ملكي متحرك', 5000, anim: true),
  ShopItem('fa6', 'زمردي', 5000, anim: true),
];

/// كاش إطار كل عضو — زي frameClass في الموقع بس مع كاش عشان مش نقرا لكل رسالة.
class FrameCache {
  static final Map<String, String> _byUid = <String, String>{};
  static final Set<String> _busy = <String>{};
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static String of(String uid) => _byUid[uid] ?? '';

  static void put(String uid, String frame) {
    if (uid.isEmpty) return;
    if (_byUid[uid] == frame) return;
    _byUid[uid] = frame;
    tick.value++;
  }

  static Future<void> ensure(String uid) async {
    if (uid.isEmpty || _byUid.containsKey(uid) || _busy.contains(uid)) return;
    _busy.add(uid);
    try {
      final snap = await db.ref('users/$uid/frame').get();
      put(uid, s(snap.value).trim());
    } catch (_) {
      put(uid, '');
    } finally {
      _busy.remove(uid);
    }
  }
}

/// بيلف حول الأفاتار عشان يبان الإطار.
class FrameAvatar extends StatefulWidget {
  const FrameAvatar({
    super.key,
    required this.uid,
    required this.name,
    this.role,
    this.size = 40,
    this.radius,
  });
  final String uid;
  final String name;
  final String? role;
  final double size;
  final double? radius;

  @override
  State<FrameAvatar> createState() => _FrameAvatarState();
}

class _FrameAvatarState extends State<FrameAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );

  @override
  void initState() {
    super.initState();
    FrameCache.ensure(widget.uid);
  }

  @override
  void didUpdateWidget(covariant FrameAvatar old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid) FrameCache.ensure(widget.uid);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: FrameCache.tick,
      builder: (context, _, __) {
        final id = FrameCache.of(widget.uid);
        final av = Avatar(
          uid: widget.uid,
          name: widget.name,
          role: widget.role,
          size: widget.size,
          radius: widget.radius,
        );
        if (id.isEmpty) return av;
        final anim = id.startsWith('fa');
        if (anim && !_c.isAnimating) {
          if (id == 'fa2') {
            _c.duration = const Duration(milliseconds: 1800);
          } else if (id == 'fa3') {
            _c.duration = const Duration(milliseconds: 1100);
          } else if (id == 'fa6') {
            _c.duration = const Duration(milliseconds: 2600);
          } else if (id == 'fa4') {
            _c.duration = const Duration(milliseconds: 5000);
          } else if (id == 'fa5') {
            _c.duration = const Duration(milliseconds: 4200);
          }
          _c.repeat();
        }
        final r = widget.radius ?? widget.size / 2;
        final pad = r * 0.14 < 2.5 ? 2.5 : r * 0.14;
        if (anim) {
          return AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final t = _c.value;
              Widget ring;
              if (id == 'fa2') {
                final k = 1 + 0.08 * (t < 0.5 ? t * 2 : (1 - t) * 2);
                ring = Transform.scale(
                  scale: k,
                  child: Container(
                    width: widget.size + pad * 2,
                    height: widget.size + pad * 2,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [Color(0xFF8B5CF6), Color(0xFF22D3EE)]),
                    ),
                  ),
                );
              } else {
                final List<Color> cs;
                if (id == 'fa1') {
                  cs = const [Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFF34D399), Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFFF472B6)];
                } else if (id == 'fa3') {
                  cs = const [Color(0xFFEF4444), Color(0xFFF97316), Color(0xFFFBBF24), Color(0xFFEF4444)];
                } else if (id == 'fa4') {
                  cs = const [Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFF22D3EE), Color(0xFFE879F9), Color(0xFF22D3EE)];
                } else if (id == 'fa5') {
                  cs = const [Color(0xFFF59E0B), Color(0xFFFFF7D6), Color(0xFFF59E0B), Color(0xFFFDE68A), Color(0xFFF59E0B)];
                } else {
                  cs = const [Color(0xFF34D399), Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFF34D399)];
                }
                ring = Transform.rotate(
                  angle: t * 6.28318,
                  child: Container(
                    width: widget.size + pad * 2,
                    height: widget.size + pad * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: cs),
                    ),
                  ),
                );
              }
              return SizedBox(
                width: widget.size + pad * 2,
                height: widget.size + pad * 2,
                child: Stack(
                  alignment: Alignment.center,
                  children: [ring, child!],
                ),
              );
            },
            child: av,
          );
        }
        // إطارات ثابتة
        List<BoxShadow>? shadow;
        Color? ringColor;
        switch (id) {
          case 'f1':
            ringColor = const Color(0xFF8B5CF6);
            break;
          case 'f2':
            ringColor = const Color(0xFFF59E0B);
            break;
          case 'f3':
            ringColor = const Color(0xFFEF4444);
            shadow = [BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.6), blurRadius: 12)];
            break;
          case 'f4':
            ringColor = const Color(0xFF22D3EE);
            shadow = [BoxShadow(color: const Color(0xFF22D3EE).withValues(alpha: 0.65), blurRadius: 14)];
            break;
          case 'f5':
            ringColor = const Color(0xFFFBBF24);
            shadow = [BoxShadow(color: const Color(0xFF7C3AED), spreadRadius: 3)];
            break;
          case 'o3':
            ringColor = const Color(0xFFEC4899);
            shadow = [BoxShadow(color: const Color(0xFFEC4899).withValues(alpha: 0.55), blurRadius: 14)];
            break;
        }
        if (ringColor == null) return av;
        return Container(
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ringColor,
            boxShadow: shadow,
          ),
          child: av,
        );
      },
    );
  }
}

/// شاشة المتجر — تبويب الإطارات زي الموقع.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.me, required this.myName, required this.myRole});
  final String me;
  final String myName;
  final String myRole;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  Timer? _rects;
  final Map<String, GlobalKey> _keys = <String, GlobalKey>{};
  bool _loading = true;
  int _coins = 0;
  int _gold = 0;
  String _frame = '';
  List<String> _own = <String>[];
  Map<String, dynamic> _prices = <String, dynamic>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _rects = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final dpr = MediaQuery.of(context).devicePixelRatio;
      for (final e in _keys.entries) {
        final b = e.value.currentContext?.findRenderObject() as RenderBox?;
        if (b == null || !b.hasSize || b.size.width < 5) continue;
        final o = b.localToGlobal(Offset.zero);
        debugPrint('SHOP_ITEM_${e.key} x=${(o.dx * dpr).round()} '
            'y=${(o.dy * dpr).round()} w=${(b.size.width * dpr).round()} '
            'h=${(b.size.height * dpr).round()}');
      }
    });
  }

  @override
  void dispose() {
    _rects?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        db.ref('users/${widget.me}/coins').get(),
        db.ref('users/${widget.me}/gold').get(),
        db.ref('users/${widget.me}/frame').get(),
        db.ref('users/${widget.me}/shop/frames').get(),
        db.ref('shop/prices').get(),
      ]);
      if (!mounted) return;
      setState(() {
        _coins = i(results[0].value);
        _gold = i(results[1].value);
        _frame = s(results[2].value).trim();
        final raw = results[3].value;
        _own = raw is List ? raw.map((e) => s(e)).where((e) => e.isNotEmpty).toList() : <String>[];
        final p = results[4].value;
        _prices = p is Map ? Map<String, dynamic>.from(p) : <String, dynamic>{};
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _priceOf(ShopItem it) {
    final p = i(_prices[it.id]);
    return p > 0 ? p : it.cost;
  }

  bool _isOwneress() => widget.myRole == 'owner' || widget.myRole == 'owneress';

  Future<void> _buyOrEquip(ShopItem it) async {
    if (_busy) return;
    if (it.owess && !_isOwneress()) return;
    setState(() => _busy = true);
    try {
      if (it.id.isEmpty) {
        await _equip('');
      } else if (_own.contains(it.id)) {
        await _equip(it.id);
      } else {
        final price = _priceOf(it);
        if (_coins < price) {
          _snack('نقاطك مش كفاية — معاك $_coins والسعر $price');
          return;
        }
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: kCard,
            title: const Text('شراء', style: TextStyle(color: kText)),
            content: Text('تشتري "${it.name}" بـ$price نقطة؟',
                style: const TextStyle(color: kText)),
            actions: [
              RectLogger(
                tag: 'SHOP_CONFIRM_NO',
                child: TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('لأ')),
              ),
              RectLogger(
                tag: 'SHOP_CONFIRM_YES',
                child: TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('اشتري')),
              ),
            ],
          ),
        );
        if (ok != true) return;
        final left = _coins - price;
        final nextOwn = [..._own, it.id];
        await db.ref('users/${widget.me}').update({
          'coins': left,
          'shop': {'frames': nextOwn},
          'frame': it.id,
        });
        if (!mounted) return;
        setState(() {
          _coins = left;
          _own = nextOwn;
          _frame = it.id;
        });
        FrameCache.put(widget.me, it.id);
        debugPrint('SHOP_BUY_OK id=${it.id} price=$price coins=$left');
        _snack('اتشرى واتفعّل ✓');
      }
    } catch (e) {
      _snack('المتجر: ${friendlyAuth(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _equip(String id) async {
    await db.ref('users/${widget.me}/frame').set(id);
    if (!mounted) return;
    setState(() => _frame = id);
    FrameCache.put(widget.me, id);
    debugPrint('SHOP_EQUIP id=$id');
    _snack(id.isEmpty ? 'اتشال' : 'اتفعّل ✓');
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: kCard2));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: const Text('المتجر')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Row(
                  children: [
                    _bal('🪙', '$_coins نقطة'),
                    const SizedBox(width: 10),
                    _bal('🟡', '$_gold ذهب'),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('إطارات', style: TextStyle(color: kText, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.78,
                  children: kFrames.where((f) => !f.owess || _isOwneress()).map((f) {
                    final owned = f.id.isEmpty || _own.contains(f.id);
                    final cur = _frame == f.id;
                    return InkWell(
                      key: _keys.putIfAbsent(f.id.isEmpty ? 'none' : f.id,
                          () => GlobalKey()),
                      onTap: _busy ? null : () => _buyOrEquip(f),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: cur ? kAccent.withValues(alpha: 0.18) : kCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: cur ? kAccent : kCard2, width: cur ? 2 : 1),
                        ),
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _FramePreview(id: f.id, size: 52),
                            const SizedBox(height: 6),
                            Text(f.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: kText, fontSize: 11)),
                            const SizedBox(height: 2),
                            Text(
                              cur ? 'مفعّل' : owned ? 'تفعيل' : '${_priceOf(f)} نقطة',
                              style: TextStyle(
                                color: cur ? kAccent : (owned ? kMuted : const Color(0xFFFBBF24)),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
    );
  }

  Widget _bal(String icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(20)),
        child: Text('$icon $text', style: const TextStyle(color: kText, fontSize: 12, fontWeight: FontWeight.bold)),
      );
}

/// معاينة إطار على أفاتار ثابت (من غير قراءة من الداتابيز).
class _FramePreview extends StatelessWidget {
  const _FramePreview({required this.id, required this.size});
  final String id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final base = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2A2438)),
      child: const Icon(Icons.person, color: Color(0xFF8B5CF6), size: 26),
    );
    if (id.isEmpty) return base;
    if (id.startsWith('fa')) {
      final List<Color> cs;
      if (id == 'fa1') {
        cs = const [Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFF34D399), Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFFF472B6)];
      } else if (id == 'fa2') {
        cs = const [Color(0xFF8B5CF6), Color(0xFF22D3EE)];
      } else if (id == 'fa3') {
        cs = const [Color(0xFFEF4444), Color(0xFFF97316), Color(0xFFFBBF24), Color(0xFFEF4444)];
      } else if (id == 'fa4') {
        cs = const [Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFFE879F9), Color(0xFF22D3EE)];
      } else if (id == 'fa5') {
        cs = const [Color(0xFFF59E0B), Color(0xFFFFF7D6), Color(0xFFFDE68A), Color(0xFFF59E0B)];
      } else {
        cs = const [Color(0xFF34D399), Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFF34D399)];
      }
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: SweepGradient(colors: cs)),
        child: base,
      );
    }
    Color c = const Color(0xFF8B5CF6);
    List<BoxShadow>? sh;
    switch (id) {
      case 'f2':
        c = const Color(0xFFF59E0B);
        break;
      case 'f3':
        c = const Color(0xFFEF4444);
        sh = [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 10)];
        break;
      case 'f4':
        c = const Color(0xFF22D3EE);
        sh = [BoxShadow(color: c.withValues(alpha: 0.65), blurRadius: 12)];
        break;
      case 'f5':
        c = const Color(0xFFFBBF24);
        sh = [BoxShadow(color: const Color(0xFF7C3AED), spreadRadius: 2)];
        break;
    }
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: sh),
      child: base,
    );
  }
}
