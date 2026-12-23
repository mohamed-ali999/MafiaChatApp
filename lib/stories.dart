import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'main.dart'
    show
        Avatar,
        asMap,
        db,
        decodeDataUrl,
        kAccent,
        kCard,
        kCard2,
        kMuted,
        kText,
        nowMs,
        s;

/// Same lifetime his site gives a story: 24 hours.
const int kStoryTtl = 86400000;

/// His six story backgrounds, in the same order (bg index is what is stored).
const List<List<Color>> kStoryBgs = [
  [Color(0xFFF59E0B), Color(0xFFEF4444)],
  [Color(0xFF0EA5E9), Color(0xFF22C55E)],
  [Color(0xFF8B5CF6), Color(0xFFEC4899)],
  [Color(0xFF14B8A6), Color(0xFF3B82F6)],
  [Color(0xFFF43F5E), Color(0xFFF59E0B)],
  [Color(0xFF334155), Color(0xFF0F172A)],
];

class Story {
  Story(this.id, this.uid, this.meta);
  final String id;
  final String uid;
  final Map<String, dynamic> meta;

  int get ts {
    final v = meta['ts'];
    if (v is int) return v;
    return int.tryParse(s(v)) ?? 0;
  }

  int get expiresAt {
    final v = meta['expiresAt'];
    if (v is int) return v;
    return int.tryParse(s(v)) ?? 0;
  }

  String get type => s(meta['type']).isEmpty ? 'text' : s(meta['type']);
  String get text => s(meta['text']);
  int get bg {
    final v = meta['bg'];
    final n = v is int ? v : int.tryParse(s(v)) ?? 0;
    if (n < 0 || n >= kStoryBgs.length) return 0;
    return n;
  }

  String get name => s(meta['name']);
  bool get fresh => DateTime.now().millisecondsSinceEpoch < expiresAt;
}

Map<String, List<Story>> _groupFrom(dynamic raw) {
  final out = <String, List<Story>>{};
  final all = asMap(raw);
  all.forEach((uid, v) {
    final m = asMap(v);
    final list = <Story>[];
    m.forEach((id, meta) {
      final st = Story(id, uid, asMap(meta));
      if (st.fresh) list.add(st);
    });
    list.sort((a, b) => a.ts.compareTo(b.ts));
    if (list.isNotEmpty) out[uid] = list;
  });
  return out;
}

// ---------------------------------------------------------------------------
// شريط الستوري فوق قائمة الغرف
// ---------------------------------------------------------------------------

class StoryTray extends StatefulWidget {
  const StoryTray({super.key, required this.uid, required this.myName});
  final String uid;
  final String myName;
  @override
  State<StoryTray> createState() => _StoryTrayState();
}

class _StoryTrayState extends State<StoryTray> {
  StreamSubscription<DatabaseEvent>? _sub;
  Map<String, List<Story>> _all = {};
  final Set<String> _seen = {};
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _sub = db.ref('storyMeta').onValue.listen((ev) {
      if (!mounted) return;
      setState(() {
        _all = _groupFrom(ev.snapshot.value);
        _ready = true;
      });
    }, onError: (_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  bool _seenAll(String uid) {
    final list = _all[uid] ?? const <Story>[];
    if (list.isEmpty) return false;
    return list.every((st) => _seen.contains('$uid/${st.id}'));
  }

  Future<void> _open(String uid) async {
    final list = _all[uid];
    if (list == null || list.isEmpty) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => StoryViewer(
        uid: uid,
        stories: list,
        myUid: widget.uid,
        onSeen: (key) => setState(() => _seen.add(key)),
        onDeleted: () {},
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox(height: 8);
    final mine = _all[widget.uid] ?? const <Story>[];
    final others = _all.keys.where((u) => u != widget.uid).toList();
    others.sort((a, b) {
      final sa = _seenAll(a) ? 1 : 0;
      final sb = _seenAll(b) ? 1 : 0;
      if (sa != sb) return sa.compareTo(sb);
      final la = (_all[a] ?? const <Story>[]).isEmpty ? 0 : _all[a]!.last.ts;
      final lb = (_all[b] ?? const <Story>[]).isEmpty ? 0 : _all[b]!.last.ts;
      return lb.compareTo(la);
    });

    return SizedBox(
      height: 104,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        children: [
          _item(
            label: 'ستوريك',
            uid: widget.uid,
            name: widget.myName,
            ring: mine.isNotEmpty,
            seen: false,
            plus: true,
            onTap: () {
              if (mine.isNotEmpty) {
                _open(widget.uid);
              } else {
                _addSheet(context, widget.uid, widget.myName);
              }
            },
          ),
          ...others.map((u) {
            final list = _all[u] ?? const <Story>[];
            final nm = list.isEmpty ? 'عضو' : (list.last.name.isEmpty ? 'عضو' : list.last.name);
            return _item(
              label: nm,
              uid: u,
              name: nm,
              ring: true,
              seen: _seenAll(u),
              plus: false,
              onTap: () => _open(u),
            );
          }),
        ],
      ),
    );
  }

  Widget _item({
    required String label,
    required String uid,
    required String name,
    required bool ring,
    required bool seen,
    required bool plus,
    required VoidCallback onTap,
  }) {
    final ringColor = !ring
        ? const Color(0xFFD8D3E8)
        : (seen ? const Color(0xFFC9C3DA) : kAccent);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 74,
        margin: const EdgeInsets.only(left: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ringColor, width: 2),
                  ),
                  child: Avatar(uid: uid, name: name, size: 52),
                ),
                if (plus)
                  Positioned(
                    bottom: -2,
                    left: -2,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: kAccent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.add, size: 12, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kMuted, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نشر ستوري
// ---------------------------------------------------------------------------

Future<void> _postStory({
  required String uid,
  required String name,
  String type = 'text',
  String text = '',
  int bg = 0,
  String? img,
}) async {
  final key = db.ref('storyMeta/$uid').push().key;
  if (key == null) throw 'مش قادر أنشر الستوري';
  final ts = nowMs();
  await db.ref('storyMeta/$uid/$key').set({
    'ts': ts,
    'expiresAt': ts + kStoryTtl,
    'type': type,
    'name': name,
  });
  if (img != null && img.isNotEmpty) {
    await db.ref('storyBody/$uid/$key').set({'img': img});
  } else {
    await db.ref('storyBody/$uid/$key').set({'text': text, 'bg': bg});
  }
}

Future<void> _addSheet(BuildContext context, String uid, String name) async {
  final choice = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Text('ستوري جديد',
                style: TextStyle(
                    color: kText, fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.image_outlined, color: kAccent),
            title: const Text('صورة', style: TextStyle(color: kText)),
            subtitle: const Text('من معرض الصور',
                style: TextStyle(color: kMuted, fontSize: 12)),
            onTap: () => Navigator.of(ctx).pop(0),
          ),
          ListTile(
            leading: const Icon(Icons.text_fields, color: kAccent),
            title: const Text('نص', style: TextStyle(color: kText)),
            subtitle: const Text('كلام على خلفية ملونة',
                style: TextStyle(color: kMuted, fontSize: 12)),
            onTap: () => Navigator.of(ctx).pop(1),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 0) {
    await _addImage(context, uid, name);
  } else {
    await _addText(context, uid, name);
  }
}

Future<void> _addText(BuildContext context, String uid, String name) async {
  final ctrl = TextEditingController();
  var bg = 0;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('ستوري نص',
            style: TextStyle(color: kText, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLength: 140,
              maxLines: 3,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => Navigator.of(ctx).pop(true),
              style: const TextStyle(color: kText, fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'اكتب حاجة…',
                hintStyle: TextStyle(color: kMuted, fontSize: 13),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: List.generate(kStoryBgs.length, (i) {
                final on = bg == i;
                return GestureDetector(
                  onTap: () => setLocal(() => bg = i),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: kStoryBgs[i]),
                      border: Border.all(
                          color: on ? kText : Colors.transparent, width: 2),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء', style: TextStyle(color: kMuted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('انشر'),
          ),
        ],
      ),
    ),
  );
  final text = ctrl.text.trim();
  ctrl.dispose();
  if (ok != true || text.isEmpty) return;
  try {
    await _postStory(uid: uid, name: name, type: 'text', text: text, bg: bg);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('مش قادر أنشر: $e')));
    }
  }
}

Future<void> _addImage(BuildContext context, String uid, String name) async {
  try {
    final picker = ImagePicker();
    final file = await picker.pickImage(
        source: ImageSource.gallery, maxWidth: 720, imageQuality: 60);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    var data = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    if (data.length > 120000) {
      final again = await picker.pickImage(
          source: ImageSource.gallery, maxWidth: 480, imageQuality: 45);
      if (again == null) return;
      final b2 = await again.readAsBytes();
      data = 'data:image/jpeg;base64,${base64Encode(b2)}';
    }
    if (data.length > 120000) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('الصورة لسه كبيرة — جرّب صورة تانية')));
      }
      return;
    }
    await _postStory(uid: uid, name: name, type: 'img', img: data);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('مش قادر أنشر: $e')));
    }
  }
}

// ---------------------------------------------------------------------------
// عارض الستوري
// ---------------------------------------------------------------------------

class StoryViewer extends StatefulWidget {
  const StoryViewer({
    super.key,
    required this.uid,
    required this.stories,
    required this.myUid,
    this.onSeen,
    this.onDeleted,
  });
  final String uid;
  final List<Story> stories;
  final String myUid;
  final void Function(String key)? onSeen;
  final VoidCallback? onDeleted;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> {
  int _i = 0;
  String? _img;
  String _bodyText = '';
  int _bodyBg = 0;
  bool _loading = false;
  Timer? _timer;
  double _progress = 0;
  static const _durMs = 6000;

  bool get _mine => widget.uid == widget.myUid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _progress = 0;
    const step = 100;
    _timer = Timer.periodic(const Duration(milliseconds: step), (t) {
      if (!mounted) return;
      setState(() => _progress += step / _durMs);
      if (_progress >= 1) {
        t.cancel();
        _step(1);
      }
    });
  }

  Future<void> _load() async {
    _timer?.cancel();
    final st = widget.stories[_i];
    setState(() {
      _img = null;
      _loading = st.type == 'img';
      _progress = 0;
    });
    if (!_mine) {
      try {
        await db.ref('storyViews/${widget.uid}/${st.id}/${widget.myUid}').set(1);
      } catch (_) {}
      widget.onSeen?.call('${widget.uid}/${st.id}');
    }
    if (st.type == 'img') {
      try {
        final snap = await db.ref('storyBody/${widget.uid}/${st.id}/img').get();
        if (!mounted) return;
        setState(() {
          _img = s(snap.value);
          _loading = false;
        });
      } catch (_) {
        if (mounted) setState(() => _loading = false);
      }
    } else {
      try {
        final snap = await db.ref('storyBody/${widget.uid}/${st.id}').get();
        final body = asMap(snap.value);
        if (!mounted) return;
        setState(() {
          _bodyText = s(body['text']);
          final b = body['bg'];
          _bodyBg = b is int ? b : int.tryParse(s(b)) ?? 0;
        });
      } catch (_) {}
    }
    if (mounted) _startTimer();
  }

  void _step(int d) {
    final next = _i + d;
    if (next < 0) {
      _load();
      return;
    }
    if (next >= widget.stories.length) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _i = next);
    _load();
  }

  Future<void> _delete() async {
    final st = widget.stories[_i];
    try {
      await db.ref('storyMeta/${widget.uid}/${st.id}').remove();
      await db.ref('storyBody/${widget.uid}/${st.id}').remove();
      await db.ref('storyViews/${widget.uid}/${st.id}').remove();
    } catch (_) {}
    widget.onDeleted?.call();
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.stories[_i];
    final int bgIndex = (_bodyBg >= 0 && _bodyBg < kStoryBgs.length) ? _bodyBg : st.bg;
    final bg = kStoryBgs[bgIndex];
    final String storyText = _bodyText.isNotEmpty ? _bodyText : st.text;
    final Uint8List? bytes = _img == null ? null : decodeDataUrl(_img!);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapUp: (d) {
          final w = MediaQuery.of(context).size.width;
          if (d.localPosition.dx < w / 2) {
            _step(-1);
          } else {
            _step(1);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (st.type == 'img' && bytes != null)
              Center(
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Center(
                      child: Text('الصورة مش مقروءة',
                          style: TextStyle(color: Colors.white70))),
                ),
              )
            else if (st.type == 'img' && _loading)
              const Center(
                  child: CircularProgressIndicator(color: Colors.white))
            else if (st.type == 'img')
              const Center(
                  child: Text('الصورة مش مقروءة',
                      style: TextStyle(color: Colors.white70)))
            else
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: bg,
                  ),
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Text(
                  storyText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.6,
                      fontWeight: FontWeight.bold),
                ),
              ),
            // progress bars
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                  child: Row(
                    children: List.generate(widget.stories.length, (k) {
                      final double v = k < _i
                          ? 1.0
                          : (k == _i ? _progress.clamp(0.0, 1.0).toDouble() : 0.0);
                      return Expanded(
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerRight,
                            widthFactor: v,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
            // header: name + close (+ delete for mine)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
                  child: Row(
                    children: [
                      Avatar(
                          uid: widget.uid,
                          name: st.name.isEmpty ? 'عضو' : st.name,
                          size: 32),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          st.name.isEmpty ? 'عضو' : st.name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (_mine)
                        IconButton(
                          onPressed: _delete,
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.white),
                        ),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
