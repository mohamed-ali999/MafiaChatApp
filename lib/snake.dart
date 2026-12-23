import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'main.dart'
    show asMap, db, kAccent, kCard, kCard2, kLine, kMuted, kText, s;

/// سلم وتعبان أونلاين — نفس شكل بيانات الموقع:
/// games/{gid}/st = {"pos":{uid:0},"turn":uid,"roll":0}
const Map<int, int> snLadders = {
  1: 38, 4: 14, 9: 31, 21: 42, 28: 84,
  36: 44, 51: 67, 71: 91, 80: 100,
};
const Map<int, int> snSnakes = {
  16: 6, 47: 26, 49: 11, 56: 53, 62: 19,
  64: 60, 87: 24, 93: 73, 95: 75, 98: 78,
};

class SnakeGameScreen extends StatefulWidget {
  const SnakeGameScreen({
    super.key,
    required this.gid,
    required this.uid,
    required this.myName,
  });
  final String gid;
  final String uid;
  final String myName;

  @override
  State<SnakeGameScreen> createState() => _SnakeGameScreenState();
}

class _SnakeGameScreenState extends State<SnakeGameScreen> {
  StreamSubscription<DatabaseEvent>? _sub;
  final GlobalKey _rollKey = GlobalKey();
  Map<String, dynamic> _d = {};
  bool _busy = false;
  bool _joined = false;
  bool _started = false;
  String _note = '';

  @override
  void initState() {
    super.initState();
    Timer.periodic(const Duration(seconds: 2), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final box = _rollKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.size.width > 10) {
        final off = box.localToGlobal(Offset.zero);
        final dpr = MediaQuery.of(context).devicePixelRatio;
        debugPrint('SNAKE_ROLL x=${(off.dx * dpr).round()} '
            'y=${(off.dy * dpr).round()} '
            'w=${(box.size.width * dpr).round()} '
            'h=${(box.size.height * dpr).round()}');
      }
    });
    _sub = db.ref('games/${widget.gid}').onValue.listen((ev) {
      if (!mounted) return;
      final d = asMap(ev.snapshot.value);
      setState(() => _d = d);
      _react(d);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<MapEntry<String, String>> _players(Map<String, dynamic> d) {
    final p = asMap(d['players']);
    final out = <MapEntry<String, String>>[];
    p.forEach((uid, v) => out.add(MapEntry(uid, s(asMap(v)['name']))));
    out.sort((a, b) {
      final sa = int.tryParse(s(asMap(p[a.key])['seat'])) ?? 9;
      final sb = int.tryParse(s(asMap(p[b.key])['seat'])) ?? 9;
      return sa.compareTo(sb);
    });
    return out;
  }

  Future<void> _react(Map<String, dynamic> d) async {
    if (d.isEmpty) return;
    final status = s(d['status']);
    final players = _players(d);
    final mine = players.any((p) => p.key == widget.uid);
    if (status == 'waiting') {
      if (!mine && players.length < 2 && !_joined) {
        _joined = true;
        try {
          final seat = players.isEmpty ? '0' : '1';
          await db.ref('games/${widget.gid}/players/${widget.uid}').set({
            'name': widget.myName.length > 20
                ? widget.myName.substring(0, 20)
                : widget.myName,
            'seat': seat,
          });
          await db.ref('games/${widget.gid}/seats/$seat').set(widget.uid);
        } catch (e) {
          _joined = false;
        }
      } else if (s(d['host']) == widget.uid &&
          players.length >= 2 &&
          !_started) {
        _started = true;
        try {
          final pos = <String, dynamic>{};
          for (final p in players) {
            pos[p.key] = 0;
          }
          await db.ref('games/${widget.gid}').update({
            'st': jsonEncode({
              'pos': pos,
              'turn': players[0].key,
              'roll': 0,
            }),
            'status': 'playing',
          });
        } catch (_) {
          _started = false;
        }
      }
    }
  }

  Map<String, dynamic>? get _st {
    final raw = s(_d['st']);
    if (raw.isEmpty) return null;
    try {
      return asMap(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  int _posOf(Map<String, dynamic> st, String uid) {
    final pos = asMap(st['pos']);
    return int.tryParse(s(pos[uid])) ?? 0;
  }

  Future<void> _roll() async {
    if (_busy) return;
    final st = _st;
    if (st == null) return;
    if (s(_d['status']) != 'playing') return;
    if (s(st['turn']) != widget.uid) {
      setState(() => _note = 'مش دورك');
      return;
    }
    setState(() {
      _busy = true;
      _note = '';
    });
    try {
      final dice = Random().nextInt(6) + 1;
      final pos = asMap(st['pos']);
      final players = _players(_d);
      final oppUid = players
          .map((p) => p.key)
          .firstWhere((u) => u != widget.uid, orElse: () => '');
      final myPos = _posOf(st, widget.uid);
      var next = myPos + dice;
      if (next > 100) next = myPos;
      var jump = '';
      if (snLadders.containsKey(next)) {
        next = snLadders[next]!;
        jump = 'سلم!';
      } else if (snSnakes.containsKey(next)) {
        next = snSnakes[next]!;
        jump = 'ثعبان!';
      }
      final newPos = <String, dynamic>{};
      pos.forEach((k, v) => newPos[k] = v);
      newPos[widget.uid] = next;
      final upd = <String, dynamic>{
        'st': jsonEncode({
          'pos': newPos,
          'turn': oppUid,
          'roll': dice,
        }),
      };
      if (next >= 100) {
        upd['status'] = 'done';
        upd['winner'] = widget.uid;
      }
      setState(() => _note = 'طلع $dice${jump.isEmpty ? '' : ' — $jump'}');
      await db.ref('games/${widget.gid}').update(upd);
    } catch (e) {
      if (mounted) setState(() => _note = 'مش قادر أرمي الزهر');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    try {
      if (s(_d['host']) == widget.uid) {
        await db.ref('games/${widget.gid}').update({
          'status': 'done',
          'winner': '',
          'canceled': 1,
        });
      } else {
        await db.ref('games/${widget.gid}/players/${widget.uid}').remove();
        await db.ref('games/${widget.gid}/seats').remove();
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final status = s(_d['status']);
    final st = _st;
    final players = _players(_d);
    final winner = s(_d['winner']);
    final turn = st == null ? '' : s(st['turn']);
    final myTurn = turn == widget.uid && status == 'playing';
    final nameOf = (String uid) {
      for (final p in players) {
        if (p.key == uid) return p.value.isEmpty ? 'عضو' : p.value;
      }
      return 'عضو';
    };
    final opp = players.firstWhere((p) => p.key != widget.uid,
        orElse: () => const MapEntry('', ''));
    final myPos = st == null ? 0 : _posOf(st, widget.uid);
    final oppPos = st == null ? 0 : _posOf(st, opp.key);
    final dice = st == null ? 0 : (int.tryParse(s(st['roll'])) ?? 0);

    String headline;
    if (_d.isEmpty) {
      headline = 'بجيب اللعبة…';
    } else if (status == 'waiting') {
      headline = players.length < 2 ? 'مستنيين خصم…' : 'بنبدأ…';
    } else if (status == 'done') {
      if (winner.isEmpty) {
        headline = 'اللعبة خلصت';
      } else if (winner == 'draw') {
        headline = 'تعادل';
      } else {
        headline = winner == widget.uid ? 'كسبت!' : '${nameOf(winner)} كسب';
      }
    } else {
      headline = myTurn ? 'دورك' : 'دور ${nameOf(turn)}';
    }

    Widget cell(int n) {
      final ladder = snLadders.containsKey(n);
      final snake = snSnakes.containsKey(n);
      final hasMe = myPos == n;
      final hasOpp = oppPos == n;
      return Container(
        decoration: BoxDecoration(
          color: ladder
              ? const Color(0xFFDDF3E4)
              : snake
                  ? const Color(0xFFFBE4E4)
                  : (n % 2 == 0 ? kCard2 : Colors.white),
          border: Border.all(color: kLine, width: 0.5),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 2,
              top: 1,
              child: Text('$n',
                  style: const TextStyle(fontSize: 8, color: kMuted)),
            ),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasMe)
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                          color: kAccent, shape: BoxShape.circle),
                    ),
                  if (hasOpp)
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(left: 2),
                      decoration: const BoxDecoration(
                          color: Color(0xFF0E7490), shape: BoxShape.circle),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final rows = <Widget>[];
    for (var r = 0; r < 10; r++) {
      final cells = <Widget>[];
      for (var c = 0; c < 10; c++) {
        final rowFromBottom = 9 - r;
        final n = rowFromBottom % 2 == 0
            ? rowFromBottom * 10 + c + 1
            : rowFromBottom * 10 + (10 - c);
        cells.add(Expanded(child: cell(n)));
      }
      rows.add(Expanded(child: Row(children: cells)));
    }

    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
        title: const Text('سلم وتعبان'),
        actions: [
          IconButton(
            onPressed: _leave,
            icon: const Icon(Icons.logout),
            tooltip: 'خروج',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: Text(headline,
                style: const TextStyle(
                    color: kText, fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('أنا: $myPos',
                    style: const TextStyle(color: kMuted, fontSize: 12.5)),
                Text('${nameOf(opp.key)}: $oppPos',
                    style: const TextStyle(color: kMuted, fontSize: 12.5)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: AspectRatio(
              aspectRatio: 1,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: rows),
              ),
            ),
          ),
          if (dice > 0)
            Text('الزهر: $dice',
                style: const TextStyle(color: kText, fontSize: 13)),
          if (_note.isNotEmpty)
            Text(_note, style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 6),
          if (myTurn)
            SizedBox(
              key: _rollKey,
              width: 200,
              height: 48,
              child: FilledButton(
                onPressed: _roll,
                style: FilledButton.styleFrom(
                  backgroundColor: kAccent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('ارمي الزهر',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          if (status == 'waiting')
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                'ابعت اللعبة لحد في الغرفة — أول واحد يدخل يلعب معاك.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kMuted, fontSize: 12, height: 1.6),
              ),
            ),
          const Spacer(),
          if (status == 'done')
            Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kAccent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('تمام'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
