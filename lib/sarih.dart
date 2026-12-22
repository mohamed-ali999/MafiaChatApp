import 'package:flutter/material.dart';

import 'main.dart' show db, s, i, asMap, nowMs, kAccent, kCard, kCard2, kText, kMuted, LiveMap;

/// Send an anonymous message to another member.
/// Returns null on success, or an Arabic error string.
Future<String?> sarihSend({
  required String me,
  required String toUid,
  required String toName,
  required String text,
}) async {
  final t = text.trim();
  if (t.isEmpty) return 'اكتب رسالتك الأول';
  if (toUid.isEmpty) return 'مفيش عضو محدد';
  final now = nowMs();
  try {
    final sent = await db.ref('sarihSent/$me').get();
    var n = 0;
    for (final v in asMap(sent.value).values) {
      if (now - i(asMap(v)['ts']) < 3600000) n++;
    }
    if (n >= 5) return 'وصلت الحد — 5 رسايل مجهولة في الساعة. جرّب بعد شوية';
  } catch (_) {}
  try {
    final ref = db.ref('sarih/$toUid').push();
    final id = ref.key;
    if (id == null) return 'مش عارف أبعت دلوقتي';
    await ref.set({'text': t, 'ts': now, 'reply': '', 'published': false});
    await db.ref('sarihSent/$me/$id').set({
      'to': toUid,
      'toName': toName,
      'text': t,
      'ts': now,
    });
    return null;
  } catch (e) {
    return 'الرسالة مبعتتش: $e';
  }
}

/// Opens the compose dialog for an anonymous message to [toUid].
Future<void> sarihCompose(
  BuildContext context, {
  required String me,
  required String toUid,
  required String toName,
}) async {
  final ctrl = TextEditingController();
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setSt) => AlertDialog(
        backgroundColor: kCard,
        title: Text('صارحني · $toName',
            style: const TextStyle(color: kText, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('رسالة مجهولة — مش هيشوف اسمك',
                style: TextStyle(color: kMuted, fontSize: 12)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 4,
              maxLength: 300,
              style: const TextStyle(color: kText),
              decoration: const InputDecoration(
                hintText: 'اكتب اللي في نفسك…',
                counterStyle: TextStyle(color: kMuted),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.of(c).pop(),
            child: const Text('إلغاء', style: TextStyle(color: kMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: busy
                ? null
                : () async {
                    setSt(() => busy = true);
                    final err = await sarihSend(
                      me: me,
                      toUid: toUid,
                      toName: toName,
                      text: ctrl.text,
                    );
                    if (!c.mounted) return;
                    setSt(() => busy = false);
                    if (err == null) {
                      Navigator.of(c).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text('وصلت لصندوق $toName من غير اسمك'),
                            backgroundColor: kCard2),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err), backgroundColor: kCard2),
                      );
                    }
                  },
            child: Text(busy ? '…' : 'ابعت'),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
}

/// The inbox: anonymous messages sent to me, with a reply box.
class SarihScreen extends StatelessWidget {
  const SarihScreen({super.key, required this.me});
  final String me;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الرسايل المجهولة')),
      body: LiveMap(
        query: () => db.ref('sarih/$me'),
        builder: (context, data, err, retry) {
          if (err != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('مش عارف أقرأ الرسايل: $err',
                      style: const TextStyle(color: kMuted)),
                  TextButton(onPressed: retry, child: const Text('حاول تاني')),
                ],
              ),
            );
          }
          if (data == null) {
            return const Center(
                child: CircularProgressIndicator(color: kAccent));
          }
          final items = data.entries
              .map((e) => {'id': e.key, ...asMap(e.value)})
              .toList()
            ..sort((a, b) => i(b['ts']).compareTo(i(a['ts'])));
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('مفيش رسايل مجهولة لسه.\nلما حد يبعتلك «صارحني» هتلاقيها هنا.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMuted)),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, idx) =>
                _SarihCard(me: me, item: items[idx]),
          );
        },
      ),
    );
  }
}

class _SarihCard extends StatefulWidget {
  const _SarihCard({required this.me, required this.item});
  final String me;
  final Map<String, dynamic> item;

  @override
  State<_SarihCard> createState() => _SarihCardState();
}

class _SarihCardState extends State<_SarihCard> {
  final _ctrl = TextEditingController();
  bool _busy = false;
  String? _reply;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _reply = s(widget.item['reply']).isEmpty ? null : s(widget.item['reply']);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final t = _ctrl.text.trim();
    if (t.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final id = s(widget.item['id']);
      await db.ref('sarih/${widget.me}/$id/reply').set(t);
      await db.ref('sarih/${widget.me}/$id/published').set(true);
      if (!mounted) return;
      setState(() {
        _reply = t;
        _editing = false;
        _ctrl.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('الرد مبعتش: $e'), backgroundColor: kCard2),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = s(widget.item['text']);
    final ts = i(widget.item['ts']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.visibility_off_outlined, size: 15, color: kMuted),
              const SizedBox(width: 6),
              const Text('مجهول', style: TextStyle(color: kMuted, fontSize: 12)),
              const Spacer(),
              Text(_ago(ts), style: const TextStyle(color: kMuted, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: kText, fontSize: 14)),
          if (_reply != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: kCard2,
                borderRadius: BorderRadius.circular(10),
                border: Border(left: BorderSide(color: kAccent, width: 2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ردك',
                      style: TextStyle(
                          color: kAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 3),
                  Text(_reply!, style: const TextStyle(color: kText, fontSize: 13)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (_editing)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    style: const TextStyle(color: kText, fontSize: 13),
                    decoration: const InputDecoration(
                        hintText: 'اكتب ردك…', isDense: true),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  height: 38,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kAccent),
                    onPressed: _busy ? null : _sendReply,
                    child: const Text('ابعت'),
                  ),
                ),
              ],
            )
          else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => setState(() => _editing = true),
                icon: const Icon(Icons.reply, size: 16, color: kAccent),
                label: Text(_reply == null ? 'رد' : 'غيّر الرد',
                    style: const TextStyle(color: kAccent, fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

  String _ago(int ts) {
    if (ts <= 0) return '';
    final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts));
    if (d.inMinutes < 1) return 'الآن';
    if (d.inMinutes < 60) return 'من ${d.inMinutes} دقيقة';
    if (d.inHours < 24) return 'من ${d.inHours} ساعة';
    return 'من ${d.inDays} يوم';
  }
}
