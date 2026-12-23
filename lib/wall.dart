import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'main.dart'
    show db, s, i, asMap, nowMs, kAccent, kCard, kCard2, kText, kMuted, Avatar,
        hhmm, roleColor, decodeDataUrl;

/// حائط الغرفة — نفس مسارات الموقع:
/// wall/{room}/{pid} = {uid,name,ts,text,img?}
/// wallcm/{room}/{pid}/{cid} = {uid,name,text,ts}
/// wallrx/{room}/{pid}/{uid} = emoji (واحد لكل عضو، والضغط تاني بيشيله)
const List<String> kWallRx = ['👍', '😂', '❤️', '😮', '😢'];

class WallScreen extends StatefulWidget {
  const WallScreen({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.uid,
    required this.prof,
  });
  final String roomId;
  final String roomName;
  final String uid;
  final Map<String, dynamic> prof;

  @override
  State<WallScreen> createState() => _WallScreenState();
}

class _WallScreenState extends State<WallScreen> {
  final _post = TextEditingController();
  final GlobalKey _fieldKey = GlobalKey();
  final GlobalKey _publishKey = GlobalKey();
  Timer? _rectTimer;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _rectTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final dpr = MediaQuery.of(context).devicePixelRatio;
      for (final e in {'WALL_FIELD': _fieldKey, 'WALL_PUBLISH': _publishKey}.entries) {
        final b = e.value.currentContext?.findRenderObject() as RenderBox?;
        if (b == null || !b.hasSize || b.size.width < 5) continue;
        final o = b.localToGlobal(Offset.zero);
        debugPrint('${e.key} x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
            'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      }
    });
  }

  @override
  void dispose() {
    _rectTimer?.cancel();
    _post.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _post.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final ref = db.ref('wall/${widget.roomId}').push();
      await ref.set(<String, dynamic>{
        'uid': widget.uid,
        'name': s(widget.prof['name']).isEmpty
            ? 'عضو'
            : s(widget.prof['name']).substring(0, s(widget.prof['name']).length > 24 ? 24 : s(widget.prof['name']).length),
        'ts': nowMs(),
        'text': text.substring(0, text.length > 600 ? 600 : text.length),
      });
      _post.clear();
      debugPrint('WALL_POST_OK ${ref.key}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('المنشور مأنشرش: $e'), backgroundColor: kCard2));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(title: Text('حائط ${widget.roomName}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: _fieldKey,
                    controller: _post,
                    style: const TextStyle(color: kText, fontSize: 13.5),
                    decoration: const InputDecoration(
                      hintText: 'اكتب على الحائط…',
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: _publishKey,
                  onPressed: _sending ? null : _send,
                  style: FilledButton.styleFrom(backgroundColor: kAccent),
                  child: const Text('انشر'),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<DatabaseEvent>(
              stream: db
                  .ref('wall/${widget.roomId}')
                  .orderByKey()
                  .limitToLast(60)
                  .onValue,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                      child: Text('مش عارف أقرا الحائط: ${snap.error}',
                          style: const TextStyle(color: kMuted)));
                }
                final data = asMap(snap.data?.snapshot.value);
                if (data.isEmpty) {
                  return const Center(
                      child: Text('الحائط فاضي — انشر أول حاجة',
                          style: TextStyle(color: kMuted)));
                }
                final ids = data.keys.toList()
                  ..sort((a, b) {
                    final ta = i(asMap(data[a])['ts']);
                    final tb = i(asMap(data[b])['ts']);
                    return tb.compareTo(ta);
                  });
                return ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: ids.length,
                  itemBuilder: (c, idx) => _WallPost(
                    roomId: widget.roomId,
                    pid: ids[idx],
                    post: asMap(data[ids[idx]]),
                    uid: widget.uid,
                    prof: widget.prof,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WallPost extends StatelessWidget {
  const _WallPost({
    required this.roomId,
    required this.pid,
    required this.post,
    required this.uid,
    required this.prof,
  });
  final String roomId;
  final String pid;
  final Map<String, dynamic> post;
  final String uid;
  final Map<String, dynamic> prof;

  Future<void> _react(String emoji) async {
    final path = 'wallrx/$roomId/$pid/$uid';
    try {
      final cur = await db.ref(path).get();
      if (s(cur.value) == emoji) {
        await db.ref(path).remove();
        debugPrint('WALL_RX_OFF $pid');
      } else {
        await db.ref(path).set(emoji);
        debugPrint('WALL_RX_ON $pid $emoji');
      }
    } catch (e) {
      debugPrint('WALL_RX_ERR $e');
    }
  }

  void _comment(BuildContext context) {
    final c = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 12, right: 12, top: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StreamBuilder<DatabaseEvent>(
              stream: db.ref('wallcm/$roomId/$pid').onValue,
              builder: (c2, snap) {
                final cm = asMap(snap.data?.snapshot.value);
                final keys = cm.keys.toList()
                  ..sort((a, b) => i(asMap(cm[a])['ts']).compareTo(i(asMap(cm[b])['ts'])));
                return SizedBox(
                  height: 240,
                  child: keys.isEmpty
                      ? const Center(
                          child: Text('مفيش تعليقات',
                              style: TextStyle(color: kMuted, fontSize: 12)))
                      : ListView.builder(
                          itemCount: keys.length,
                          itemBuilder: (c3, i2) {
                            final m = asMap(cm[keys[i2]]);
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: RichText(
                                text: TextSpan(children: [
                                  TextSpan(
                                      text: '${s(m['name']).isEmpty ? 'عضو' : s(m['name'])}: ',
                                      style: TextStyle(
                                          color: roleColor(s(m['role'])),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold)),
                                  TextSpan(
                                      text: s(m['text']),
                                      style: const TextStyle(
                                          color: kText, fontSize: 12.5)),
                                ]),
                              ),
                            );
                          },
                        ),
                );
              },
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: c,
                    style: const TextStyle(color: kText, fontSize: 13),
                    decoration: const InputDecoration(hintText: 'اكتب تعليق…'),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: kAccent, size: 20),
                  onPressed: () async {
                    final text = c.text.trim();
                    if (text.isEmpty) return;
                    final cid = 'c${nowMs().toRadixString(36)}';
                    try {
                      await db.ref('wallcm/$roomId/$pid/$cid').set({
                        'uid': uid,
                        'name': s(prof['name']).isEmpty ? 'عضو' : s(prof['name']),
                        'text': text.substring(0, text.length > 200 ? 200 : text.length),
                        'ts': nowMs(),
                      });
                      c.clear();
                      debugPrint('WALL_CM_OK $cid');
                    } catch (e) {
                      debugPrint('WALL_CM_ERR $e');
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = s(post['img']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCard2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(
                  uid: s(post['uid']),
                  name: s(post['name']),
                  role: '',
                  size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s(post['name']).isEmpty ? 'عضو' : s(post['name']),
                    style: const TextStyle(
                        color: kText,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5)),
              ),
              Text(hhmm(post['ts']),
                  style: const TextStyle(color: kMuted, fontSize: 10)),
            ],
          ),
          const SizedBox(height: 6),
          Text(s(post['text']),
              style: const TextStyle(color: kText, fontSize: 13.5, height: 1.6)),
          if (img.isNotEmpty && decodeDataUrl(img) != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(decodeDataUrl(img)!,
                    width: 240, fit: BoxFit.cover),
              ),
            ),
          const SizedBox(height: 8),
          StreamBuilder<DatabaseEvent>(
            stream: db.ref('wallrx/$roomId/$pid').onValue,
            builder: (c, snap) {
              final rx = asMap(snap.data?.snapshot.value);
              final mine = s(rx[uid]);
              final counts = <String, int>{};
              for (final v in rx.values) {
                final e = s(v);
                if (e.isEmpty) continue;
                counts[e] = (counts[e] ?? 0) + 1;
              }
              return Row(
                children: [
                  for (final e in kWallRx)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: InkWell(
                        onTap: () => _react(e),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: mine == e
                                ? kAccent.withValues(alpha: 0.28)
                                : kCard,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            (counts[e] ?? 0) > 0 ? '$e ${counts[e]}' : e,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  StreamBuilder<DatabaseEvent>(
                    stream: db.ref('wallcm/$roomId/$pid').onValue,
                    builder: (c2, snap2) {
                      final n = asMap(snap2.data?.snapshot.value).length;
                      return TextButton(
                        onPressed: () => _comment(context),
                        child: Text('تعليقات $n',
                            style: const TextStyle(color: kMuted, fontSize: 11.5)),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
