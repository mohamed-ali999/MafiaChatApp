import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'main.dart'
    show asMap, db, kAccent, kCard, kCard2, kLine, kMuted, kText, s;

/// شطرنج أونلاين — نفس شكل بيانات الموقع:
/// games/{gid}/st = {"b":"64 حرف","last":[from,to]} و games/{gid}/turn = uid
const String chStart =
    'rnbqkbnrpppppppp................................PPPPPPPPRNBQKBNR';

String chColorOf(String c) => c == '.' ? '' : (c == c.toUpperCase() ? 'w' : 'b');

List<List<int>> chPseudo(String b, int i) {
  final p = b[i];
  final r = i ~/ 8, c = i % 8;
  final t = p.toLowerCase();
  final color = chColorOf(p);
  final other = color == 'w' ? 'b' : 'w';
  final out = <List<int>>[];
  bool inside(int rr, int cc) => rr >= 0 && rr < 8 && cc >= 0 && cc < 8;
  void ray(int dr, int dc) {
    var rr = r + dr, cc = c + dc;
    while (inside(rr, cc)) {
      final q = b[rr * 8 + cc];
      if (q == '.') {
        out.add([i, rr * 8 + cc]);
      } else {
        if (chColorOf(q) == other) out.add([i, rr * 8 + cc]);
        break;
      }
      rr += dr;
      cc += dc;
    }
  }

  switch (t) {
    case 'p':
      final dir = color == 'w' ? -1 : 1;
      final startRow = color == 'w' ? 6 : 1;
      if (inside(r + dir, c) && b[(r + dir) * 8 + c] == '.') {
        out.add([i, (r + dir) * 8 + c]);
        if (r == startRow && b[(r + 2 * dir) * 8 + c] == '.') {
          out.add([i, (r + 2 * dir) * 8 + c]);
        }
      }
      for (final dc in [-1, 1]) {
        final rr = r + dir, cc = c + dc;
        if (inside(rr, cc) && chColorOf(b[rr * 8 + cc]) == other) {
          out.add([i, rr * 8 + cc]);
        }
      }
      break;
    case 'n':
      for (final d in [
        [-2, -1], [-2, 1], [-1, -2], [-1, 2],
        [1, -2], [1, 2], [2, -1], [2, 1]
      ]) {
        final rr = r + d[0], cc = c + d[1];
        if (inside(rr, cc) && chColorOf(b[rr * 8 + cc]) != color) {
          out.add([i, rr * 8 + cc]);
        }
      }
      break;
    case 'b':
      ray(-1, -1);
      ray(-1, 1);
      ray(1, -1);
      ray(1, 1);
      break;
    case 'r':
      ray(-1, 0);
      ray(1, 0);
      ray(0, -1);
      ray(0, 1);
      break;
    case 'q':
      ray(-1, -1);
      ray(-1, 1);
      ray(1, -1);
      ray(1, 1);
      ray(-1, 0);
      ray(1, 0);
      ray(0, -1);
      ray(0, 1);
      break;
    case 'k':
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final rr = r + dr, cc = c + dc;
          if (inside(rr, cc) && chColorOf(b[rr * 8 + cc]) != color) {
            out.add([i, rr * 8 + cc]);
          }
        }
      }
      break;
  }
  return out;
}

String chApply(String b, List<int> m) {
  final a = b.split('');
  var p = a[m[0]];
  a[m[0]] = '.';
  if (p == 'P' && m[1] < 8) p = 'Q';
  if (p == 'p' && m[1] >= 56) p = 'q';
  a[m[1]] = p;
  return a.join();
}

bool chAttacked(String b, int sq, String by) {
  for (var i = 0; i < 64; i++) {
    final p = b[i];
    if (p == '.' || chColorOf(p) != by) continue;
    for (final m in chPseudo(b, i)) {
      if (m[1] == sq) return true;
    }
  }
  return false;
}

bool chInCheck(String b, String color) {
  final k = b.indexOf(color == 'w' ? 'K' : 'k');
  if (k < 0) return false;
  return chAttacked(b, k, color == 'w' ? 'b' : 'w');
}

List<List<int>> chLegal(String b, String color) {
  final out = <List<int>>[];
  for (var i = 0; i < 64; i++) {
    final p = b[i];
    if (p == '.' || chColorOf(p) != color) continue;
    for (final m in chPseudo(b, i)) {
      if (!chInCheck(chApply(b, m), color)) out.add(m);
    }
  }
  return out;
}

String chGlyph(String p) {
  switch (p) {
    case 'K': return '\u2654';
    case 'Q': return '\u2655';
    case 'R': return '\u2656';
    case 'B': return '\u2657';
    case 'N': return '\u2658';
    case 'P': return '\u2659';
    case 'k': return '\u265A';
    case 'q': return '\u265B';
    case 'r': return '\u265C';
    case 'b': return '\u265D';
    case 'n': return '\u265E';
    case 'p': return '\u265F';
    default: return '';
  }
}

class ChessGameScreen extends StatefulWidget {
  const ChessGameScreen({
    super.key,
    required this.gid,
    required this.uid,
    required this.myName,
  });
  final String gid;
  final String uid;
  final String myName;

  @override
  State<ChessGameScreen> createState() => _ChessGameScreenState();
}

class _ChessGameScreenState extends State<ChessGameScreen> {
  StreamSubscription<DatabaseEvent>? _sub;
  final GlobalKey _boardKey = GlobalKey();
  Map<String, dynamic> _d = {};
  int _sel = -1;
  List<List<int>> _legal = const [];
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
      final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.size.width > 10) {
        final off = box.localToGlobal(Offset.zero);
        final dpr = MediaQuery.of(context).devicePixelRatio;
        debugPrint('CHESS_BOARD x=${(off.dx * dpr).round()} '
            'y=${(off.dy * dpr).round()} '
            'w=${(box.size.width * dpr).round()}');
        t.cancel();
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
          await db.ref('games/${widget.gid}').update({
            'st': jsonEncode({
              'b': chStart,
              'last': [-1, -1],
            }),
            'turn': players[0].key,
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

  String get _myColor {
    final players = _players(_d);
    if (players.isEmpty) return 'w';
    return players[0].key == widget.uid ? 'w' : 'b';
  }

  Future<void> _tap(int sq) async {
    if (_busy) return;
    final st = _st;
    if (st == null) return;
    if (s(_d['status']) != 'playing') return;
    if (s(_d['turn']) != widget.uid) {
      setState(() => _note = 'مش دورك');
      return;
    }
    final b = s(st['b']);
    if (b.length != 64) return;
    final color = _myColor;
    if (_sel >= 0 && _legal.any((m) => m[1] == sq)) {
      final from = _sel;
      setState(() {
        _busy = true;
        _note = '';
        _sel = -1;
        _legal = const [];
      });
      try {
        final nb = chApply(b, [from, sq]);
        final opp = color == 'w' ? 'b' : 'w';
        final players = _players(_d);
        final oppUid = players
            .map((p) => p.key)
            .firstWhere((u) => u != widget.uid, orElse: () => '');
        final upd = <String, dynamic>{
          'st': jsonEncode({
            'b': nb,
            'last': [from, sq],
          }),
          'turn': oppUid,
        };
        if (chLegal(nb, opp).isEmpty) {
          upd['status'] = 'done';
          upd['winner'] = chInCheck(nb, opp) ? widget.uid : 'draw';
        }
        await db.ref('games/${widget.gid}').update(upd);
      } catch (e) {
        if (mounted) setState(() => _note = 'مش قادر ألعب الحركة');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (b[sq] != '.' && chColorOf(b[sq]) == color) {
      final moves = chLegal(b, color).where((m) => m[0] == sq).toList();
      setState(() {
        _sel = sq;
        _legal = moves;
        _note = '';
      });
    } else {
      setState(() {
        _sel = -1;
        _legal = const [];
      });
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
    final turn = s(_d['turn']);
    final b = st == null ? chStart : s(st['b']);
    final board = b.length == 64 ? b : chStart;
    final flip = _myColor == 'b';
    final nameOf = (String uid) {
      for (final p in players) {
        if (p.key == uid) return p.value.isEmpty ? 'عضو' : p.value;
      }
      return 'عضو';
    };
    final whiteUid = players.isNotEmpty ? players[0].key : '';
    final blackUid = players.length > 1 ? players[1].key : '';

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
      headline = turn == widget.uid ? 'دورك' : 'دور ${nameOf(turn)}';
    }

    return Scaffold(
      backgroundColor: kCard,
      appBar: AppBar(
        title: const Text('شطرنج'),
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
                _side('\u265A', nameOf(blackUid),
                    turn == blackUid && status == 'playing'),
                _side('\u2654', nameOf(whiteUid),
                    turn == whiteUid && status == 'playing'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.all(12),
            child: AspectRatio(
              aspectRatio: 1,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: GridView.builder(
                  key: _boardKey,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 8),
                  itemCount: 64,
                  itemBuilder: (context, i) {
                    final sq = flip ? 63 - i : i;
                    final piece = board[sq];
                    final dark = ((sq ~/ 8) + (sq % 8)) % 2 == 1;
                    final isSel = _sel == sq;
                    final isTarget = _legal.any((m) => m[1] == sq);
                    return InkWell(
                      onTap: status == 'playing' ? () => _tap(sq) : null,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSel
                              ? const Color(0xFFD8C9FB)
                              : dark
                                  ? const Color(0xFFEDE7FB)
                                  : Colors.white,
                          border: Border.all(color: kLine, width: 0.5),
                        ),
                        alignment: Alignment.center,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (isTarget)
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                    color: Color(0x556D28D9),
                                    shape: BoxShape.circle),
                              ),
                            Text(
                              chGlyph(piece),
                              style: TextStyle(
                                fontSize: 26,
                                height: 1.0,
                                color: piece == piece.toUpperCase()
                                    ? const Color(0xFF241D3D)
                                    : const Color(0xFF0E7490),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (_note.isNotEmpty)
            Text(_note, style: const TextStyle(color: kMuted, fontSize: 12)),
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

  Widget _side(String glyph, String name, bool active) {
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
          child: Text(glyph,
              style: TextStyle(
                  color: active ? Colors.white : kText,
                  fontSize: 15)),
        ),
        const SizedBox(width: 6),
        Text(name.isEmpty ? 'عضو' : name,
            style: const TextStyle(color: kText, fontSize: 12.5)),
      ],
    );
  }
}
