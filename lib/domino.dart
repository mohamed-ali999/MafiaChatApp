import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'main.dart'
    show asMap, db, kAccent, kCard, kCard2, kLine, kMuted, kText, s;

/// دومينو أونلاين — نفس شكل بيانات الموقع:
/// games/{gid}/st = {"chain":[[a,b],...],"hands":{uid:[[a,b],...]},"turn":uid}
const List<List<int>> domAll = [
  [0, 0], [0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6],
  [1, 1], [1, 2], [1, 3], [1, 4], [1, 5], [1, 6],
  [2, 2], [2, 3], [2, 4], [2, 5], [2, 6],
  [3, 3], [3, 4], [3, 5], [3, 6],
  [4, 4], [4, 5], [4, 6],
  [5, 5], [5, 6],
  [6, 6],
];

int domPips(List<List<int>> hand) =>
    hand.fold(0, (a, t) => a + t[0] + t[1]);

class DominoGameScreen extends StatefulWidget {
  const DominoGameScreen({
    super.key,
    required this.gid,
    required this.uid,
    required this.myName,
  });
  final String gid;
  final String uid;
  final String myName;

  @override
  State<DominoGameScreen> createState() => _DominoGameScreenState();
}

class _DominoGameScreenState extends State<DominoGameScreen> {
  StreamSubscription<DatabaseEvent>? _sub;
  final GlobalKey _handKey = GlobalKey();
  final GlobalKey _passKey = GlobalKey();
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
      final box = _handKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.size.width > 10) {
        final off = box.localToGlobal(Offset.zero);
        final dpr = MediaQuery.of(context).devicePixelRatio;
        debugPrint('DOMINO_HAND x=${(off.dx * dpr).round()} '
            'y=${(off.dy * dpr).round()} '
            'w=${(box.size.width * dpr).round()} '
            'h=${(box.size.height * dpr).round()}');
        final pb = _passKey.currentContext?.findRenderObject() as RenderBox?;
        if (pb != null && pb.hasSize) {
          final po = pb.localToGlobal(Offset.zero);
          debugPrint('PASS_BTN x=${(po.dx * dpr).round()} '
              'y=${(po.dy * dpr).round()} '
              'w=${(pb.size.width * dpr).round()} '
              'h=${(pb.size.height * dpr).round()}');
        }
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
          final tiles = domAll.map((t) => [t[0], t[1]]).toList();
          tiles.shuffle();
          final hands = <String, dynamic>{};
          for (final p in players) {
            final hand = tiles.take(7).toList();
            tiles.removeRange(0, hand.length);
            hands[p.key] = hand;
          }
          await db.ref('games/${widget.gid}').update({
            'st': jsonEncode({
              'chain': <dynamic>[],
              'hands': hands,
              'turn': players[0].key,
              'pass': 0,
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

  List<List<int>> _hand(Map<String, dynamic> st) {
    final hands = asMap(st['hands']);
    final mine = hands[widget.uid];
    if (mine is! List) return [];
    return mine
        .map((t) => (t as List).map((x) => int.tryParse(s(x)) ?? 0).toList())
        .toList();
  }

  List<List<int>> _chain(Map<String, dynamic> st) {
    final c = st['chain'];
    if (c is! List) return [];
    return c
        .map((t) => (t as List).map((x) => int.tryParse(s(x)) ?? 0).toList())
        .toList();
  }

  bool _canPlay(List<int> tile, List<List<int>> chain) {
    if (chain.isEmpty) return true;
    final left = chain.first[0];
    final right = chain.last[1];
    return tile[0] == left ||
        tile[1] == left ||
        tile[0] == right ||
        tile[1] == right;
  }

  Future<void> _play(int idx) async {
    if (_busy) return;
    final st = _st;
    if (st == null) return;
    if (s(_d['status']) != 'playing') return;
    if (s(st['turn']) != widget.uid) {
      setState(() => _note = 'مش دورك');
      return;
    }
    final hand = _hand(st);
    final chain = _chain(st);
    if (idx < 0 || idx >= hand.length) return;
    final tile = hand[idx];
    if (!_canPlay(tile, chain)) {
      setState(() => _note = 'القطعة دي مش بتلعب');
      return;
    }
    setState(() {
      _busy = true;
      _note = '';
    });
    try {
      final newChain = chain.map((t) => [t[0], t[1]]).toList();
      var placed = false;
      if (newChain.isEmpty) {
        newChain.add([tile[0], tile[1]]);
        placed = true;
      } else {
        final right = newChain.last[1];
        final left = newChain.first[0];
        if (tile[0] == right) {
          newChain.add([tile[0], tile[1]]);
          placed = true;
        } else if (tile[1] == right) {
          newChain.add([tile[1], tile[0]]);
          placed = true;
        } else if (tile[1] == left) {
          newChain.insert(0, [tile[0], tile[1]]);
          placed = true;
        } else if (tile[0] == left) {
          newChain.insert(0, [tile[1], tile[0]]);
          placed = true;
        }
      }
      if (!placed) {
        setState(() {
          _note = 'القطعة دي مش بتلعب';
          _busy = false;
        });
        return;
      }
      final newHand = hand.map((t) => [t[0], t[1]]).toList()..removeAt(idx);
      final hands = <String, dynamic>{};
      asMap(st['hands']).forEach((k, v) {
        if (k == widget.uid) {
          hands[k] = newHand;
        } else {
          hands[k] = v;
        }
      });
      final players = _players(_d);
      final oppUid = players
          .map((p) => p.key)
          .firstWhere((u) => u != widget.uid, orElse: () => '');
      final upd = <String, dynamic>{
        'st': jsonEncode({
          'chain': newChain,
          'hands': hands,
          'turn': oppUid,
          'pass': 0,
        }),
      };
      if (newHand.isEmpty) {
        upd['status'] = 'done';
        upd['winner'] = widget.uid;
      }
      await db.ref('games/${widget.gid}').update(upd);
    } catch (e) {
      if (mounted) setState(() => _note = 'مش قادر ألعب القطعة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pass() async {
    final st = _st;
    if (st == null || _busy) return;
    if (s(st['turn']) != widget.uid) return;
    final hand = _hand(st);
    final chain = _chain(st);
    if (hand.any((t) => _canPlay(t, chain))) {
      setState(() => _note = 'عندك قطع بتلعب');
      return;
    }
    final players = _players(_d);
    final oppUid = players
        .map((p) => p.key)
        .firstWhere((u) => u != widget.uid, orElse: () => '');
    final pass = (int.tryParse(s(st['pass'])) ?? 0) + 1;
    final upd = <String, dynamic>{
      'st': jsonEncode({
        'chain': _chain(st),
        'hands': asMap(st['hands']),
        'turn': oppUid,
        'pass': pass,
      }),
    };
    final hands = asMap(st['hands']);
    final oppHand = hands[oppUid] is List ? (hands[oppUid] as List) : [];
    final oppCan = oppHand.any((t) {
      final tt = (t as List).map((x) => int.tryParse(s(x)) ?? 0).toList();
      return _canPlay(tt, _chain(st));
    });
    if (!oppCan) {
      // الكل قفل: اللي فاضل في إيده أقل هو اللي يكسب
      final myP = domPips(_hand(st));
      final oppP = domPips(oppHand
          .map((t) => (t as List).map((x) => int.tryParse(s(x)) ?? 0).toList())
          .toList());
      upd['status'] = 'done';
      upd['winner'] = myP < oppP
          ? widget.uid
          : myP > oppP
              ? oppUid
              : 'draw';
    }
    try {
      await db.ref('games/${widget.gid}').update(upd);
    } catch (_) {
      if (mounted) setState(() => _note = 'مش قادر أباص');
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

  Widget _tile(List<int> t, {bool can = true, VoidCallback? onTap, double w = 46}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: w,
        height: w,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: can ? Colors.white : kCard2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: can ? kAccent : kLine, width: can ? 1.4 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${t[0]}',
                style: TextStyle(
                    fontSize: w * 0.34,
                    fontWeight: FontWeight.bold,
                    color: can ? kText : kMuted)),
            Container(width: w * 0.5, height: 1, color: kLine),
            Text('${t[1]}',
                style: TextStyle(
                    fontSize: w * 0.34,
                    fontWeight: FontWeight.bold,
                    color: can ? kText : kMuted)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = s(_d['status']);
    final st = _st;
    final players = _players(_d);
    final winner = s(_d['winner']);
    final chain = st == null ? <List<int>>[] : _chain(st);
    final hand = st == null ? <List<int>>[] : _hand(st);
    final turn = st == null ? '' : s(st['turn']);
    final myTurn = turn == widget.uid && status == 'playing';
    final canPlayAny = hand.any((t) => _canPlay(t, chain));
    final nameOf = (String uid) {
      for (final p in players) {
        if (p.key == uid) return p.value.isEmpty ? 'عضو' : p.value;
      }
      return 'عضو';
    };
    final opp = players.firstWhere((p) => p.key != widget.uid,
        orElse: () => const MapEntry('', ''));
    final handsMap = st == null ? <String, dynamic>{} : asMap(st['hands']);
    final oppCount =
        handsMap[opp.key] is List ? (handsMap[opp.key] as List).length : 0;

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

    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
        title: const Text('دومينو'),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(headline,
                style: const TextStyle(
                    color: kText, fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('أنا: ${hand.length}',
                    style: const TextStyle(color: kMuted, fontSize: 12.5)),
                Text('${nameOf(opp.key)}: $oppCount',
                    style: const TextStyle(color: kMuted, fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 70,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: kCard2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kLine),
            ),
            child: chain.isEmpty
                ? const Center(
                    child: Text('الطاولة فاضية — العب أول قطعة',
                        style: TextStyle(color: kMuted, fontSize: 12)))
                : ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final t in chain) _tile(t, w: 42),
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('قطعك',
                  style: const TextStyle(color: kMuted, fontSize: 12)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Container(
              key: _handKey,
              height: 58,
              child: LayoutBuilder(builder: (hctx, cons) {
                final slot = cons.maxWidth / 7;
                final tiles = <Widget>[];
                for (var i = 0; i < 7; i++) {
                  tiles.add(SizedBox(
                    width: slot,
                    child: Center(
                      child: i < hand.length
                          ? _tile(hand[i],
                              can: myTurn && _canPlay(hand[i], chain),
                              w: 46,
                              onTap: myTurn ? () => _play(i) : null)
                          : const SizedBox.shrink(),
                    ),
                  ));
                }
                return Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(children: tiles),
                );
              }),
            ),
          ),
          if (_note.isNotEmpty)
            Text(_note, style: const TextStyle(color: kMuted, fontSize: 12)),
          if (myTurn && !canPlayAny && chain.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: 160,
                height: 42,
                child: OutlinedButton(
                  key: _passKey,
                  onPressed: _pass,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kAccent),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('باص',
                      style: TextStyle(
                          color: kAccent, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          if (status == 'waiting')
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'ابعت اللعبة لحد في الغرفة — أول واحد يدخل يلعب معاك.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kMuted, fontSize: 12, height: 1.6),
              ),
            ),
          const Spacer(),
          if (status == 'done')
            Padding(
              padding: const EdgeInsets.all(16),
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
