import 'package:firebase_database/firebase_database.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import 'main.dart'
    show db, s, i, asMap, nowMs, kAccent, kCard, kCard2, kText, kMuted, RectLogger;

/// استطلاعات الغرفة — نفس شكل الموقع:
/// polls/{room}/{pid} = {q, o:[...], ts, by, closed}
/// polls/{room}/{pid}/v/{uid} = رقم الاختيار
/// والرسالة في الشات نوعها poll و meta.pid
class PollCard extends StatelessWidget {
  const PollCard({
    super.key,
    required this.roomId,
    required this.pid,
    required this.uid,
  });
  final String roomId;
  final String pid;
  final String uid;

  Future<void> _vote(int idx, Map<String, dynamic> poll) async {
    try {
      final v = asMap(poll['v']);
      if (v[uid] != null) {
        debugPrint('POLL_ALREADY_VOTED $pid');
        return;
      }
      if (poll['closed'] == true) return;
      await db.ref('polls/$roomId/$pid/v/$uid').set(idx);
      debugPrint('POLL_VOTE_OK $pid idx=$idx');
    } catch (e) {
      debugPrint('POLL_VOTE_ERR $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DatabaseEvent>(
      stream: db.ref('polls/$roomId/$pid').onValue,
      builder: (c, snap) {
        final poll = asMap(snap.data?.snapshot.value);
        if (poll.isEmpty) {
          return const Text('[استطلاع مش موجود]',
              style: TextStyle(color: kMuted, fontSize: 12));
        }
        final opts = (poll['o'] is List)
            ? (poll['o'] as List).map((e) => s(e)).toList()
            : <String>[];
        final votes = asMap(poll['v']);
        final counts = List<int>.filled(opts.length, 0);
        for (final v in votes.values) {
          final idx = i(v);
          if (idx >= 0 && idx < counts.length) counts[idx]++;
        }
        final total = counts.fold<int>(0, (a, b) => a + b);
        final myVote = votes[uid] == null ? -1 : i(votes[uid]);
        final closed = poll['closed'] == true;
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kCard2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAccent.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bar_chart, size: 16, color: kAccent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(s(poll['q']),
                        style: const TextStyle(
                            color: kText,
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold)),
                  ),
                  if (closed)
                    const Text('مقفول',
                        style: TextStyle(color: kMuted, fontSize: 10)),
                ],
              ),
              const SizedBox(height: 8),
              for (var idx = 0; idx < opts.length; idx++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: RectLogger(
                    tag: 'POLL_OPT$idx',
                    child: InkWell(
                    onTap: closed ? null : () => _vote(idx, poll),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: myVote == idx
                            ? kAccent.withValues(alpha: 0.22)
                            : kCard,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(opts[idx],
                                style: const TextStyle(
                                    color: kText, fontSize: 12.5)),
                          ),
                          Text(
                            total == 0
                                ? '0'
                                : '${counts[idx]} · ${((counts[idx] / total) * 100).round()}%',
                            style: const TextStyle(color: kMuted, fontSize: 11),
                          ),
                          if (myVote == idx)
                            const Padding(
                              padding: EdgeInsetsDirectional.only(start: 6),
                              child: Icon(Icons.check_circle,
                                  size: 14, color: kAccent),
                            ),
                        ],
                      ),
                    ),
                    ),
                  ),
                ),
              Text('$total صوت',
                  style: const TextStyle(color: kMuted, fontSize: 10.5)),
            ],
          ),
        );
      },
    );
  }
}

/// شيت إنشاء استطلاع: سؤال + اختيارين على الأقل، وبعدها بيبعت رسالة poll في الشات.
Future<bool> showCreatePoll(
  BuildContext context, {
  required String roomId,
  required String roomName,
  required String uid,
  required Map<String, dynamic> prof,
}) async {
  final q = TextEditingController();
  final o1 = TextEditingController();
  final o2 = TextEditingController();
  final o3 = TextEditingController();
  final kQ = GlobalKey(), kO1 = GlobalKey(), kO2 = GlobalKey(), kPub = GlobalKey();
  var busy = false;
  String err = '';

  final ok = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (ctx) {
      Timer.periodic(const Duration(seconds: 2), (t) {
        final c = ctx as BuildContext?;
        if (c == null || !c.mounted) {
          t.cancel();
          return;
        }
        final dpr = MediaQuery.of(c).devicePixelRatio;
        for (final e in {'POLL_Q': kQ, 'POLL_O1': kO1, 'POLL_O2': kO2, 'POLL_PUBLISH': kPub}.entries) {
          final b = e.value.currentContext?.findRenderObject() as RenderBox?;
          if (b == null || !b.hasSize || b.size.width < 5) continue;
          final o = b.localToGlobal(Offset.zero);
          debugPrint('${e.key} x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
              'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
        }
      });
      return StatefulBuilder(
      builder: (ctx2, setState) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx2).viewInsets.bottom,
            left: 14,
            right: 14,
            top: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('استطلاع جديد',
                style: TextStyle(
                    color: kText, fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              key: kQ,
              controller: q,
              style: const TextStyle(color: kText, fontSize: 13),
              decoration: const InputDecoration(
                  hintText: 'السؤال', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              key: kO1,
              controller: o1,
              style: const TextStyle(color: kText, fontSize: 13),
              decoration: const InputDecoration(
                  hintText: 'اختيار 1', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              key: kO2,
              controller: o2,
              style: const TextStyle(color: kText, fontSize: 13),
              decoration: const InputDecoration(
                  hintText: 'اختيار 2', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: o3,
              style: const TextStyle(color: kText, fontSize: 13),
              decoration: const InputDecoration(
                  hintText: 'اختيار 3 (اختياري)', border: OutlineInputBorder()),
            ),
            if (err.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(err,
                    style: const TextStyle(
                        color: Color(0xFFF87171), fontSize: 11.5)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: kPub,
                    onPressed: busy
                        ? null
                        : () async {
                            final question = q.text.trim();
                            final opts = [o1.text.trim(), o2.text.trim(), o3.text.trim()]
                                .where((e) => e.isNotEmpty)
                                .toList();
                            if (question.length < 3) {
                              setState(() => err = 'اكتب سؤال الاستطلاع');
                              return;
                            }
                            if (opts.length < 2) {
                              setState(() => err = 'محتاج اختيارين على الأقل');
                              return;
                            }
                            setState(() {
                              busy = true;
                              err = '';
                            });
                            try {
                              final ref = db.ref('polls/$roomId').push();
                              await ref.set(<String, dynamic>{
                                'q': question.substring(0, question.length > 120 ? 120 : question.length),
                                'o': opts,
                                'ts': nowMs(),
                                'by': uid,
                                'closed': false,
                              });
                              await db.ref('rooms/$roomId/messages').push().set({
                                'uid': uid,
                                'name': s(prof['name']).isEmpty ? 'عضو' : s(prof['name']),
                                'role': s(prof['role']).isEmpty ? 'member' : s(prof['role']),
                                'color': s(prof['color']).isEmpty ? '#22d3ee' : s(prof['color']),
                                'type': 'poll',
                                'text': 'استطلاع: $question',
                                'meta': {'pid': ref.key},
                                'ts': nowMs(),
                              });
                              debugPrint('POLL_CREATE_OK ${ref.key}');
                              if (ctx2.mounted) Navigator.pop(ctx2, true);
                            } catch (e) {
                              debugPrint('POLL_CREATE_ERR $e');
                              setState(() {
                                busy = false;
                                err = 'الاستطلاع مأنشرش: $e';
                              });
                            }
                          },
                    style: FilledButton.styleFrom(backgroundColor: kAccent),
                    child: const Text('انشر الاستطلاع'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
      );
    },
  );
  return ok == true;
}
