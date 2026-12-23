import 'dart:async';

import 'package:flutter/material.dart';

import 'gifts_data.dart';
import 'levels.dart';
import 'main.dart' show db, kCard, kCard2, kAccent, kText, kMuted, s, i, nowMs, friendlyAuth;

/// شيت الهدايا: بيتبعت من كارت العضو، زي الموقع.
/// الموقع بيسمح تدفع نقاط أو ذهب، والهدايا الفاخرة بالذهب بس، وفيه كمية.
class GiftSheet extends StatefulWidget {
  const GiftSheet({
    super.key,
    required this.me,
    required this.myName,
    required this.toUid,
    required this.toName,
    required this.roomId,
    required this.balance,
    this.gold = 0,
  });

  final String me;
  final String myName;
  final String toUid;
  final String toName;
  final String roomId;
  final int balance;
  final int gold;

  @override
  State<GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<GiftSheet> {
  Timer? _t;
  final GlobalKey _payCoinsKey = GlobalKey();
  final GlobalKey _payGoldKey = GlobalKey();
  final GlobalKey _qtyUpKey = GlobalKey();
  final GlobalKey _qtyDownKey = GlobalKey();
  final Map<String, GlobalKey> _giftKeys = <String, GlobalKey>{};
  String _cat = 'love';
  String _pay = 'coins';
  int _qty = 1;
  bool _busy = false;
  String _err = '';

  static const Map<String, String> _catNames = {
    'love': 'حب',
    'animals': 'حيوانات',
    'food': 'أكل',
    'cosmos': 'فضاء',
    'season': 'مناسبات',
    'fun': 'مرح',
    'lux': 'فاخرة',
  };

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final dpr = MediaQuery.of(context).devicePixelRatio;
      void one(GlobalKey? k, String tag) {
        if (k == null) return;
        final b = k.currentContext?.findRenderObject() as RenderBox?;
        if (b == null || !b.hasSize || b.size.width < 5) return;
        final o = b.localToGlobal(Offset.zero);
        debugPrint('$tag x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
            'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      }

      one(_payCoinsKey, 'GIFT_PAY_COINS');
      one(_payGoldKey, 'GIFT_PAY_GOLD');
      one(_qtyUpKey, 'GIFT_QTY_UP');
      one(_qtyDownKey, 'GIFT_QTY_DOWN');
      for (final e in _giftKeys.entries) {
        one(e.value, 'GIFT_ITEM_${e.key}');
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  int _unit(Map<String, dynamic> g) => _pay == 'gold' ? goldOf(g) : i(g['cost']);

  int _bal() => _pay == 'gold' ? widget.gold : widget.balance;

  Future<void> _send(Map<String, dynamic> g) async {
    if (_busy) return;
    if (goldOnly(g) && _pay != 'gold') {
      setState(() => _err = 'الهدية دي بالذهب بس');
      return;
    }
    final unit = _unit(g);
    final total = unit * _qty;
    if (total > _bal()) {
      setState(() => _err = _pay == 'gold'
          ? 'ذهبك مش كفاية — ناقصك ${total - _bal()}'
          : 'رصيدك مش كفاية — ناقصك ${total - _bal()} نقطة');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final ts = nowMs();
      final field = _pay == 'gold' ? 'gold' : 'coins';
      final ref = db.ref('users/${widget.me}/$field');
      final snap = await ref.get();
      final now = i(snap.value);
      if (now < total) {
        throw _pay == 'gold' ? 'ذهبك مش كفاية' : 'رصيدك مش كفاية';
      }
      await ref.set(now - total);
      final payload = <String, dynamic>{
        'from': widget.me,
        'fromName': widget.myName,
        'to': widget.toUid,
        'toName': widget.toName,
        'giftKey': s(g['key']),
        'giftName': s(g['name']),
        'emoji': s(g['emoji']),
        'cost': unit,
        'paidWith': _pay,
        'price': total,
        'unitPrice': unit,
        'qty': _qty,
        'ts': ts,
        'room': widget.roomId,
      };
      try {
        await db.ref('gifts/${widget.toUid}').push().set(payload);
      } catch (e) {
        try {
          await ref.set(now);
        } catch (_) {}
        throw 'الهدية مبعتتش — اتخصم منك $total، كلم الإدارة ترجّعهم';
      }
      try {
        await db.ref('sentGifts/${widget.me}').push().set(payload);
      } catch (_) {}
      try {
        await db.ref('giftFeed').push().set(<String, dynamic>{
          'from': widget.me,
          'fromName': widget.myName,
          'toName': widget.toName,
          'emoji': s(g['emoji']),
          'giftName': s(g['name']),
          'cost': total,
          'paidWith': _pay,
          'qty': _qty,
          'room': widget.roomId,
          'ts': ts,
        });
      } catch (_) {}
      try {
        await db.ref('notifs/${widget.toUid}').push().set(<String, dynamic>{
          'text': '${widget.myName} بعتلك هدية ${s(g['emoji'])} ${s(g['name'])}'
              '${_qty > 1 ? ' ×$_qty' : ''}',
          'ts': ts,
          'icon': '🎁',
          'by': widget.me,
          'byName': widget.myName,
        });
      } catch (_) {}
      // خبرة الهدية زي الموقع (+12)
      try {
        final xpRef = db.ref('users/${widget.me}/xp');
        final x = await xpRef.get();
        await xpRef.set(i(x.value) + xpGift);
      } catch (_) {}
      debugPrint('GIFT_SEND_OK key=${s(g['key'])} pay=$_pay qty=$_qty '
          'unit=$unit total=$total left=${now - total}');
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _err = friendlyAuth(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gifts = kGifts.where((g) => s(g['cat']) == _cat).toList();
    final unit = gifts.isEmpty ? 0 : _unit(gifts.first);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: const BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('هدية لـ ${widget.toName}',
              style: const TextStyle(
                  color: kText, fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('رصيدك: ${widget.balance} نقطة · ${widget.gold} ذهب',
              style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _payChip('coins', 'نقاط', _payCoinsKey),
              const SizedBox(width: 8),
              _payChip('gold', 'ذهب', _payGoldKey),
              const Spacer(),
              IconButton(
                key: _qtyDownKey,
                onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                icon: const Icon(Icons.remove_circle_outline, color: kMuted),
                visualDensity: VisualDensity.compact,
              ),
              Text('×$_qty',
                  style: const TextStyle(color: kText, fontWeight: FontWeight.bold)),
              IconButton(
                key: _qtyUpKey,
                onPressed: _qty < 99 ? () => setState(() => _qty++) : null,
                icon: const Icon(Icons.add_circle_outline, color: kMuted),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: _catNames.entries.map((e) {
                final on = e.key == _cat;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: on,
                    onSelected: (_) => setState(() {
                      _cat = e.key;
                      _err = '';
                      if (_cat == 'lux') _pay = 'gold';
                    }),
                    selectedColor: kAccent,
                    backgroundColor: kCard2,
                    labelStyle: TextStyle(
                        color: on ? Colors.white : kMuted, fontSize: 12),
                  ),
                );
              }).toList(),
            ),
          ),
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_err,
                  style: const TextStyle(color: Color(0xFFF87171), fontSize: 12)),
            ),
          const SizedBox(height: 10),
          SizedBox(
            height: 240,
            child: GridView.count(
              crossAxisCount: 4,
              childAspectRatio: 0.8,
              children: gifts.map((g) {
                final price = _unit(g);
                final only = goldOnly(g);
                final afford = price * _qty <= _bal() && (!only || _pay == 'gold');
                return InkWell(
                  key: _giftKeys.putIfAbsent(s(g['key']), () => GlobalKey()),
                  onTap: _busy ? null : () => _send(g),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: kCard2,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(s(g['emoji']), style: const TextStyle(fontSize: 26)),
                        const SizedBox(height: 4),
                        Text(s(g['name']),
                            style: const TextStyle(color: kText, fontSize: 11)),
                        Text(only ? '$price ذهب' : '$price',
                            style: TextStyle(
                                color: afford ? kMuted : const Color(0xFFF87171),
                                fontSize: 10)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: SizedBox(
                  width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kAccent)),
            ),
        ],
      ),
    );
  }

  Widget _payChip(String v, String label, GlobalKey k) {
    final on = _pay == v;
    return InkWell(
      key: k,
      onTap: () => setState(() {
        _pay = v;
        _err = '';
      }),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: on ? kAccent : kCard2,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                color: on ? Colors.white : kMuted,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
      ),
    );
  }
}
