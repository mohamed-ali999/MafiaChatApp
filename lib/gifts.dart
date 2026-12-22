import 'package:flutter/material.dart';

import 'gifts_data.dart';
import 'main.dart' show db, kCard, kCard2, kAccent, kText, kMuted, s, i, nowMs, friendlyAuth;

/// شيت الهدايا: بيتبعت من كارت العضو، زي الموقع.
class GiftSheet extends StatefulWidget {
  const GiftSheet({
    super.key,
    required this.me,
    required this.myName,
    required this.toUid,
    required this.toName,
    required this.roomId,
    required this.balance,
  });

  final String me;
  final String myName;
  final String toUid;
  final String toName;
  final String roomId;
  final int balance;

  @override
  State<GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<GiftSheet> {
  String _cat = 'love';
  bool _busy = false;
  String _err = '';

  static const Map<String, String> _catNames = {
    'love': 'حب',
    'animals': 'حيوانات',
    'food': 'أكل',
    'cosmos': 'فضاء',
    'season': 'مناسبات',
  };

  Future<void> _send(Map<String, dynamic> g) async {
    if (_busy) return;
    final price = i(g['cost']);
    if (price > widget.balance) {
      setState(() => _err = 'رصيدك مش كفاية — ناقصك ${price - widget.balance} نقطة');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final ts = nowMs();
      // خصم من الرصيد (transaction على نفس العقدة اللي الموقع بيستخدمها)
      final ref = db.ref('users/${widget.me}/coins');
      final snap = await ref.get();
      final now = i(snap.value);
      if (now < price) {
        throw 'رصيدك مش كفاية';
      }
      await ref.set(now - price);
      try {
        await db.ref('gifts/${widget.toUid}').push().set(<String, dynamic>{
        'from': widget.me,
        'fromName': widget.myName,
        'to': widget.toUid,
        'toName': widget.toName,
        'giftKey': s(g['key']),
        'giftName': s(g['name']),
        'emoji': s(g['emoji']),
        'cost': price,
        'paidWith': 'coins',
        'price': price,
        'unitPrice': price,
        'qty': 1,
        'ts': ts,
        'room': widget.roomId,
        });
      } catch (e) {
        try {
          await ref.set(now);
        } catch (_) {}
        throw 'الهدية مبعتتش — اتخصم منك $price نقطة، كلم الإدارة ترجّعهم';
      }
      try {
        await db.ref('sentGifts/${widget.me}').push().set(<String, dynamic>{
          'to': widget.toUid,
          'toName': widget.toName,
          'giftKey': s(g['key']),
          'giftName': s(g['name']),
          'emoji': s(g['emoji']),
          'cost': price,
          'paidWith': 'coins',
          'price': price,
          'unitPrice': price,
          'qty': 1,
          'ts': ts,
        });
      } catch (_) {}
      try {
        await db.ref('giftFeed').push().set(<String, dynamic>{
          'from': widget.me,
          'fromName': widget.myName,
          'toName': widget.toName,
          'emoji': s(g['emoji']),
          'giftName': s(g['name']),
          'cost': price,
          'room': widget.roomId,
          'ts': ts,
        });
      } catch (_) {}
      try {
        await db.ref('notifs/${widget.toUid}').push().set(<String, dynamic>{
          'text': '${widget.myName} بعتلك هدية ${s(g['emoji'])} ${s(g['name'])}',
          'ts': ts,
          'icon': '🎁',
          'by': widget.me,
          'byName': widget.myName,
        });
      } catch (_) {}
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
          Text('رصيدك: ${widget.balance} نقطة',
              style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 10),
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
                    onSelected: (_) => setState(() => _cat = e.key),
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
                final price = i(g['cost']);
                final afford = price <= widget.balance;
                return InkWell(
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
                        Text('$price',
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
}
