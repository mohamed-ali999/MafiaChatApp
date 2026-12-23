import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'chess.dart';
import 'domino.dart';

import 'main.dart'
    show asMap, db, kAccent, kCard, kCard2, kLine, kMuted, kText, nowMs, s;

/// آخر غرفة فتحها العضو — بندخل منها على الألعاب من تاب الألعاب.
String onlineGamesRoom = '';

/// الألعاب الأونلاين في الغرفة — نفس شكل بيانات الموقع:
/// games/{gid} = {type, room, host, ts, status, max, seats{0,1}, players{uid:{name,seat}}, st, winner}
class OnlineGamesPanel extends StatefulWidget {
  const OnlineGamesPanel({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.uid,
    required this.myName,
  });
  final String roomId;
  final String roomName;
  final String uid;
  final String myName;

  @override
  State<OnlineGamesPanel> createState() => _OnlineGamesPanelState();
}

class _OnlineGamesPanelState extends State<OnlineGamesPanel> {
  StreamSubscription<DatabaseEvent>? _sub;
  List<MapEntry<String, Map<String, dynamic>>> _games = [];
  bool _ready = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sub = db.ref('games').onValue.listen((ev) {
      if (!mounted) return;
      final all = asMap(ev.snapshot.value);
      final list = <MapEntry<String, Map<String, dynamic>>>[];
      all.forEach((gid, v) {
        final g = asMap(v);
        if (g.isEmpty) return;
        if (widget.roomId.isNotEmpty && s(g['room']) != widget.roomId) return;
        final status = s(g['status']);
        if (status == 'done' || status == 'canceled') return;
        list.add(MapEntry(gid, g));
      });
      list.sort((a, b) {
        final ta = int.tryParse(s(a.value['ts'])) ?? 0;
        final tb = int.tryParse(s(b.value['ts'])) ?? 0;
        return tb.compareTo(ta);
      });
      setState(() {
        _games = list;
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

  Future<void> _create(String type) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var room = widget.roomId;
      if (room.isEmpty) {
        final snap = await db.ref('rooms').get();
        final rooms = asMap(snap.value).entries
            .map((e) => MapEntry(e.key, asMap(e.value)))
            .where((e) => e.value.isNotEmpty)
            .toList();
        rooms.sort((a, b) {
          final oa = int.tryParse(s(a.value['order'])) ?? 99;
          final ob = int.tryParse(s(b.value['order'])) ?? 99;
          if (oa != ob) return oa.compareTo(ob);
          return s(a.value['name']).compareTo(s(b.value['name']));
        });
        if (rooms.isEmpty) throw 'مفيش غرف';
        room = rooms.first.key;
      }
      final gid = db.ref('games').push().key;
      if (gid == null) throw 'مش قادر أعمل لعبة';
      await db.ref('games/$gid').set({
        'type': type,
        'k': type,
        'room': room,
        'host': widget.uid,
        'ts': nowMs(),
        'status': 'waiting',
        'max': 2,
        'seats': {'0': widget.uid},
        'players': {
          widget.uid: {'name': widget.myName, 'seat': '0'},
        },
      });
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => type == 'chess'
            ? ChessGameScreen(
                gid: gid,
                uid: widget.uid,
                myName: widget.myName,
              )
            : type == 'domino'
                ? DominoGameScreen(
                    gid: gid,
                    uid: widget.uid,
                    myName: widget.myName,
                  )
                : XoGameScreen(
                gid: gid,
                uid: widget.uid,
                myName: widget.myName,
              ),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('مش قادر أعمل لعبة: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _typeAr(String t) {
    switch (t) {
      case 'xo':
        return 'إكس أو';
      case 'chess':
        return 'شطرنج';
      case 'domino':
        return 'دومينو';
      case 'ludo':
        return 'لودو';
      case 'snake':
        return 'سلم وتعبان';
      case 'sudoku':
        return 'سودوكو';
      default:
        return t;
    }
  }

  String _typeEmoji(String t) {
    switch (t) {
      case 'xo':
        return '⭕';
      case 'chess':
        return '♟️';
      case 'domino':
        return '🁣';
      case 'ludo':
        return '🎲';
      case 'snake':
        return '🐍';
      case 'sudoku':
        return '🔢';
      default:
        return '🎮';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
          title: Text(widget.roomName.isEmpty
              ? 'ألعاب أونلاين'
              : 'ألعاب ${widget.roomName}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _create('xo'),
                      style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('إكس أو',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _create('chess'),
                      style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('شطرنج',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _create('domino'),
                      style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('دومينو',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: !_ready
                ? const Center(
                    child: CircularProgressIndicator(color: kAccent))
                : _games.isEmpty
                    ? const Center(
                        child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'مفيش ألعاب شغالة في الغرفة.\nاعمل لعبة وخلّي حد من الأعضاء يدخل يلعب معاك.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: kMuted, fontSize: 13, height: 1.6),
                        ),
                      ))
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _games.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final gid = _games[i].key;
                          final g = _games[i].value;
                          final type = s(g['type']).isEmpty ? s(g['k']) : s(g['type']);
                          final players = asMap(g['players']);
                          final hostName = s(asMap(players[s(g['host'])])['name']);
                          final playing = s(g['status']) == 'playing';
                          return Material(
                            color: kCard2,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => type == 'xo'
                                      ? XoGameScreen(
                                          gid: gid,
                                          uid: widget.uid,
                                          myName: widget.myName,
                                        )
                                      : type == 'chess'
                                          ? ChessGameScreen(
                                              gid: gid,
                                              uid: widget.uid,
                                              myName: widget.myName,
                                            )
                                          : type == 'domino'
                                              ? DominoGameScreen(
                                                  gid: gid,
                                                  uid: widget.uid,
                                                  myName: widget.myName,
                                                )
                                              : _OtherGame(type: _typeAr(type)),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Text(_typeEmoji(type),
                                        style: const TextStyle(fontSize: 22)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _typeAr(type),
                                            style: const TextStyle(
                                                color: kText,
                                                fontSize: 15,
                                                fontWeight: FontWeight.bold),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${hostName.isEmpty ? 'عضو' : hostName} · '
                                            '${players.length}/2 · '
                                            '${playing ? 'شغالة' : 'بتستنى خصم'}',
                                            style: const TextStyle(
                                                color: kMuted, fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(playing ? Icons.play_arrow : Icons.login,
                                        color: kAccent, size: 20),
                                  ],
                                ),
                              ),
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

class _OtherGame extends StatelessWidget {
  const _OtherGame({required this.type});
  final String type;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(title: Text(type)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لعبة $type بتتفتح من الموقع لحد ما نخلصها هنا.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, fontSize: 13, height: 1.6),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// إكس أو أونلاين — نفس منطق الموقع
// ---------------------------------------------------------------------------

class XoGameScreen extends StatefulWidget {
  const XoGameScreen({
    super.key,
    required this.gid,
    required this.uid,
    required this.myName,
  });
  final String gid;
  final String uid;
  final String myName;

  @override
  State<XoGameScreen> createState() => _XoGameScreenState();
}

class _XoGameScreenState extends State<XoGameScreen> {
  StreamSubscription<DatabaseEvent>? _sub;
  Map<String, dynamic> _d = {};
  bool _busy = false;
  bool _joined = false;
  bool _started = false;
  String _note = '';

  @override
  void initState() {
    super.initState();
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
    p.forEach((uid, v) {
      out.add(MapEntry(uid, s(asMap(v)['name'])));
    });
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
      } else if (s(d['host']) == widget.uid && players.length >= 2 && !_started) {
        _started = true;
        final st = {
          'b': List<String>.filled(9, ''),
          'turn': players[0].key,
          'x': players[0].key,
          'o': players[1].key,
        };
        try {
          await db.ref('games/${widget.gid}').update({
            'st': jsonEncode(st),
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

  String _win(List<String> b) {
    const lines = [
      [0, 1, 2], [3, 4, 5], [6, 7, 8],
      [0, 3, 6], [1, 4, 7], [2, 5, 8],
      [0, 4, 8], [2, 4, 6],
    ];
    for (final l in lines) {
      final a = b[l[0]], c = b[l[1]], e = b[l[2]];
      if (a.isNotEmpty && a == c && c == e) return a;
    }
    if (b.every((x) => x.isNotEmpty)) return 'draw';
    return '';
  }

  Future<void> _play(int i) async {
    if (_busy) return;
    final st = _st;
    if (st == null) return;
    if (s(_d['status']) != 'playing') return;
    final b = (st['b'] as List).map((e) => s(e)).toList();
    if (b.length < 9 || b[i].isNotEmpty) return;
    if (s(st['turn']) != widget.uid) {
      setState(() => _note = 'مش دورك');
      return;
    }
    setState(() {
      _busy = true;
      _note = '';
    });
    try {
      final mark = s(st['x']) == widget.uid ? 'X' : 'O';
      final nb = List<String>.from(b);
      nb[i] = mark;
      final r = _win(nb);
      if (r.isNotEmpty) {
        await db.ref('games/${widget.gid}').update({
          'st': jsonEncode({
            'b': nb,
            'turn': s(st['turn']),
            'x': s(st['x']),
            'o': s(st['o']),
          }),
          'status': 'done',
          'winner': r == 'draw' ? 'draw' : widget.uid,
        });
      } else {
        await db.ref('games/${widget.gid}').update({
          'st': jsonEncode({
            'b': nb,
            'turn': s(st['x']) == widget.uid ? s(st['o']) : s(st['x']),
            'x': s(st['x']),
            'o': s(st['o']),
          }),
        });
      }
    } catch (e) {
      if (mounted) setState(() => _note = 'مش قادر ألعب الحركة');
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
    final xUid = st == null ? '' : s(st['x']);
    final oUid = st == null ? '' : s(st['o']);
    final turn = st == null ? '' : s(st['turn']);
    final board = st == null
        ? List<String>.filled(9, '')
        : (st['b'] as List).map((e) => s(e)).toList();
    final nameOf = (String uid) {
      for (final p in players) {
        if (p.key == uid) return p.value.isEmpty ? 'عضو' : p.value;
      }
      return 'عضو';
    };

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
        headline = winner == widget.uid
            ? 'كسبت!'
            : '${nameOf(winner)} كسب';
      }
    } else {
      headline = turn == widget.uid ? 'دورك' : 'دور ${nameOf(turn)}';
    }

    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
        title: const Text('إكس أو'),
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Text(headline,
                style: const TextStyle(
                    color: kText, fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _side('X', nameOf(xUid), xUid == turn && status == 'playing'),
                _side('O', nameOf(oUid), oUid == turn && status == 'playing'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.all(20),
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: 9,
                itemBuilder: (context, i) {
                  final v = i < board.length ? board[i] : '';
                  return InkWell(
                    onTap: status == 'playing' ? () => _play(i) : null,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: kCard2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kLine),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        v,
                        style: TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.bold,
                          color: v == 'X' ? kAccent : const Color(0xFF0E7490),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          if (_note.isNotEmpty)
            Text(_note, style: const TextStyle(color: kMuted, fontSize: 12)),
          if (status == 'waiting')
            Padding(
              padding: const EdgeInsets.all(16),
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

  Widget _side(String mark, String name, bool active) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? kAccent : kCard2,
            shape: BoxShape.circle,
            border: Border.all(color: kLine),
          ),
          child: Text(mark,
              style: TextStyle(
                  color: active ? Colors.white : kText,
                  fontWeight: FontWeight.bold,
                  fontSize: 14)),
        ),
        const SizedBox(width: 6),
        Text(name.isEmpty ? 'عضو' : name,
            style: const TextStyle(color: kText, fontSize: 12.5)),
      ],
    );
  }
}
