import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'main.dart' show kCard, kCard2, kAccent, kText, kMuted;
import 'online_games.dart';

/// ألعاب بتشتغل من غير سيرفر — نفس ألعاب الموقع اللي مش محتاجة خصم رصيد.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key, required this.uid, required this.myName});
  final String uid;
  final String myName;

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  final Map<String, GlobalKey> _keys = <String, GlobalKey>{};
  Timer? _rectTimer;

  @override
  void initState() {
    super.initState();
    _rectTimer = Timer.periodic(const Duration(seconds: 2), (_) => _logRects());
  }

  @override
  void dispose() {
    _rectTimer?.cancel();
    super.dispose();
  }

  void _logRects() {
    if (!mounted) return;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    for (final e in _keys.entries) {
      final b = e.value.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize || b.size.width < 5) continue;
      final o = b.localToGlobal(Offset.zero);
      debugPrint('GAMES_TILE ${e.key} x=${(o.dx * dpr).round()} '
          'y=${(o.dy * dpr).round()} w=${(b.size.width * dpr).round()} '
          'h=${(b.size.height * dpr).round()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
          _tile(
            context,
            keyId: 'online',
            emoji: '🎮',
            name: 'ألعاب أونلاين',
            sub: 'إكس أو مع عضو تاني في الغرفة',
            builder: (_) => OnlineGamesPanel(
              roomId: onlineGamesRoom,
              roomName: '',
              uid: widget.uid,
              myName: widget.myName,
            ),
          ),
          _tile(
            context,
            keyId: 'rps',
            emoji: '✊',
            name: 'حجر ورقة مقص',
            sub: 'ضد البوت — جولات متتالية',
            builder: (_) => const RpsScreen(),
          ),
          _tile(
            context,
            keyId: 'sudoku',
            emoji: '🔢',
            name: 'سودوكو',
            sub: 'شبكة 9×9 — تحقق من الحل',
            builder: (_) => const SudokuScreen(),
          ),
          _tile(
            context,
            keyId: 'snake',
            emoji: '🐍',
            name: 'سلم وتعبان',
            sub: '100 خانة — ضد البوت',
            builder: (_) => const SnakesScreen(),
          ),
          _tile(
            context,
            keyId: 'domino',
            emoji: '🎲',
            name: 'دومينو',
            sub: 'ضد البوت — 7 قطع لكل واحد',
            builder: (_) => const DominoScreen(),
          ),
          const SizedBox(height: 18),
          const Text(
            'ألعاب أونلاين شغالة جوه الغرفة: إكس أو، شطرنج، دومينو، سلم وتعبان. لودو لسه من الموقع.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 12, height: 1.5),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context,
      {required String keyId,
      required String emoji,
      required String name,
      required String sub,
      required WidgetBuilder builder}) {
    return Padding(
      key: _keys.putIfAbsent(keyId, () => GlobalKey()),
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: kCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: builder)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 26)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              color: kText,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(sub,
                          style: const TextStyle(color: kMuted, fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: kMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// حجر ورقة مقص
// ---------------------------------------------------------------------------

class RpsScreen extends StatefulWidget {
  const RpsScreen({super.key});
  @override
  State<RpsScreen> createState() => _RpsScreenState();
}

class _RpsScreenState extends State<RpsScreen> {
  static const _moves = ['✊', '✋', '✌️'];
  static const _names = ['حجر', 'ورقة', 'مقص'];
  int _me = 0;
  int _bot = 0;
  int _draw = 0;
  String _last = '';
  bool _busy = false;

  void _play(int i) {
    if (_busy) return;
    setState(() {
      _busy = true;
      final b = Random().nextInt(3);
      if (i == b) {
        _draw++;
        _last = 'تعادل — البوت اختار ${_names[b]}';
      } else if ((i == 0 && b == 2) || (i == 1 && b == 0) || (i == 2 && b == 1)) {
        _me++;
        _last = 'كسبت — البوت اختار ${_names[b]}';
      } else {
        _bot++;
        _last = 'خسرت — البوت اختار ${_names[b]}';
      }
    });
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _busy = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حجر ورقة مقص')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _score('كسبت', _me),
                _score('تعادل', _draw),
                _score('خسرت', _bot),
              ],
            ),
            const Spacer(),
            Text(_last.isEmpty ? 'اختار حركتك' : _last,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kText, fontSize: 16)),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(3, (i) {
                return InkWell(
                  onTap: () => _play(i),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 90,
                    height: 90,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kCard2,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(_moves[i], style: const TextStyle(fontSize: 40)),
                  ),
                );
              }),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _score(String label, int v) {
    return Column(
      children: [
        Text('$v',
            style: const TextStyle(
                color: kText, fontSize: 22, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: kMuted, fontSize: 12)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// سودوكو
// ---------------------------------------------------------------------------

class SudokuScreen extends StatefulWidget {
  const SudokuScreen({super.key});
  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen> {
  final GlobalKey _gKey = GlobalKey();
  final GlobalKey _padKey = GlobalKey();
  final GlobalKey _checkKey = GlobalKey();

  void _logRects() {
    Timer.periodic(const Duration(seconds: 2), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      void one(GlobalKey k, String tag) {
        final b = k.currentContext?.findRenderObject() as RenderBox?;
        if (b == null || !b.hasSize || b.size.width < 10) return;
        final o = b.localToGlobal(Offset.zero);
        final dpr = MediaQuery.of(context).devicePixelRatio;
        debugPrint('$tag x=${(o.dx * dpr).round()} y=${(o.dy * dpr).round()} '
            'w=${(b.size.width * dpr).round()} h=${(b.size.height * dpr).round()}');
      }

      one(_gKey, 'SUDOKU_GRID');
      one(_padKey, 'SUDOKU_PAD');
      one(_checkKey, 'SUDOKU_CHECK');
    });
  }

  static const List<String> _puzzles = [
    '530070000600195000098000060800060003400803001700020006060000280000419005000080079',
    '000260701680070090190004500820100040004602900050003028009300074040050036703018000',
    '300000000005009000200504000020000700160000058704310600000890100000067080000005437',
  ];

  late List<List<int>> _grid;
  late List<List<bool>> _fixed;
  int _selR = -1;
  int _selC = -1;
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _load(Random().nextInt(_puzzles.length));
    _logRects();
  }

  void _load(int idx) {
    final p = _puzzles[idx];
    _grid = List.generate(9, (r) => List.generate(9, (c) => int.parse(p[r * 9 + c])));
    _fixed = List.generate(9, (r) => List.generate(9, (c) => _grid[r][c] != 0));
    _selR = -1;
    _selC = -1;
    _msg = '';
  }

  void _put(int v) {
    if (_selR < 0 || _selC < 0) {
      setState(() => _msg = 'اختار خانة الأول');
      return;
    }
    if (_fixed[_selR][_selC]) {
      setState(() => _msg = 'الخانة دي ثابتة');
      return;
    }
    setState(() {
      _grid[_selR][_selC] = v;
      _msg = '';
    });
  }

  bool _valid() {
    for (int i = 0; i < 9; i++) {
      final rs = <int>{}, cs = <int>{};
      for (int j = 0; j < 9; j++) {
        final a = _grid[i][j], b = _grid[j][i];
        if (a == 0 || b == 0) return false;
        if (!rs.add(a) || !cs.add(b)) return false;
      }
    }
    for (int br = 0; br < 3; br++) {
      for (int bc = 0; bc < 3; bc++) {
        final seen = <int>{};
        for (int r = 0; r < 3; r++) {
          for (int c = 0; c < 3; c++) {
            if (!seen.add(_grid[br * 3 + r][bc * 3 + c])) return false;
          }
        }
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سودوكو'),
        actions: [
          IconButton(
            tooltip: 'لعبة جديدة',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              _load(Random().nextInt(_puzzles.length));
            }),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    key: _gKey,
                    decoration: BoxDecoration(
                      color: kCard,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 9),
                      itemCount: 81,
                      itemBuilder: (context, i) {
                        final r = i ~/ 9, c = i % 9;
                        final v = _grid[r][c];
                        final fixed = _fixed[r][c];
                        final sel = r == _selR && c == _selC;
                        final thickR = r % 3 == 0, thickC = c % 3 == 0;
                        return InkWell(
                          onTap: () => setState(() {
                            _selR = r;
                            _selC = c;
                            _msg = '';
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: sel ? kAccent.withValues(alpha: 0.25) : null,
                              border: Border(
                                top: BorderSide(
                                    color: thickR ? kMuted : kCard2,
                                    width: thickR ? 1.2 : 0.5),
                                left: BorderSide(
                                    color: thickC ? kMuted : kCard2,
                                    width: thickC ? 1.2 : 0.5),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              v == 0 ? '' : '$v',
                              style: TextStyle(
                                color: fixed ? kText : kAccent,
                                fontSize: 18,
                                fontWeight:
                                    fixed ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (_msg.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_msg,
                    style: const TextStyle(color: Color(0xFFF87171), fontSize: 12)),
              ),
            const SizedBox(height: 10),
            Row(
              key: _padKey,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ...List.generate(5, (i) => _num(i + 1)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ...List.generate(4, (i) => _num(i + 6)),
                _num(0, label: 'مسح'),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              key: _checkKey,
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: () {
                  setState(() {
                    _msg = _valid() ? 'تمام — الحل صح ✅' : 'لسه فيه غلط أو خانة فاضية';
                  });
                },
                child: const Text('تحقق من الحل'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _num(int v, {String? label}) {
    return InkWell(
      onTap: () => _put(v),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 54,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: kCard2,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label ?? '$v',
            style: const TextStyle(color: kText, fontSize: 16)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// سلم وتعبان
// ---------------------------------------------------------------------------

class SnakesScreen extends StatefulWidget {
  const SnakesScreen({super.key});
  @override
  State<SnakesScreen> createState() => _SnakesScreenState();
}

class _SnakesScreenState extends State<SnakesScreen> {
  static const Map<int, int> _jump = {
    16: 6, 47: 26, 49: 11, 56: 53, 62: 19, 64: 60, 87: 24, 93: 73, 95: 75, 98: 78,
    1: 38, 4: 14, 9: 31, 21: 42, 28: 84, 36: 44, 51: 67, 71: 91, 80: 100,
  };

  int _me = 0;
  int _bot = 0;
  int _dice = 0;
  bool _busy = false;
  String _msg = 'دورك — ارمي الزهر';

  Future<void> _roll() async {
    if (_busy || _me >= 100 || _bot >= 100) return;
    setState(() => _busy = true);
    final rnd = Random();
    final d = rnd.nextInt(6) + 1;
    setState(() {
      _dice = d;
      _me = _step(_me, d);
      _msg = _me >= 100 ? 'كسبت!' : 'انت: $_me';
    });
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    if (_me < 100) {
      final bd = rnd.nextInt(6) + 1;
      setState(() {
        _bot = _step(_bot, bd);
        _msg = _bot >= 100 ? 'البوت كسب — جرب تاني' : 'البوت رمى $bd ثم $_bot';
      });
    }
    if (mounted) setState(() => _busy = false);
  }

  int _step(int pos, int d) {
    var p = pos + d;
    if (p > 100) p = pos;
    if (_jump.containsKey(p)) p = _jump[p]!;
    return p;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سلم وتعبان')),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Text('انت: $_me', style: const TextStyle(color: kText, fontSize: 16)),
                Text('البوت: $_bot', style: const TextStyle(color: kMuted, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 10),
                    itemCount: 100,
                    itemBuilder: (context, i) {
                      final n = 100 - i;
                      final snake = _jump.containsKey(n) && _jump[n]! < n;
                      final ladder = _jump.containsKey(n) && _jump[n]! > n;
                      final here = n == _me, botHere = n == _bot;
                      return Container(
                        margin: const EdgeInsets.all(0.5),
                        decoration: BoxDecoration(
                          color: here
                              ? kAccent.withValues(alpha: 0.45)
                              : botHere
                                  ? const Color(0xFF34D399).withValues(alpha: 0.35)
                                  : kCard2,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('$n',
                                style: const TextStyle(color: kMuted, fontSize: 8)),
                            if (snake) const Text('S', style: TextStyle(fontSize: 7, color: Color(0xFFF87171))),
                            if (ladder) const Text('L', style: TextStyle(fontSize: 7, color: Color(0xFF34D399))),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(_msg, style: const TextStyle(color: kText, fontSize: 14)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: _busy ? null : _roll,
                child: Text(_busy ? 'الزهر: $_dice' : 'ارمي الزهر',
                    style: const TextStyle(fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// دومينو
// ---------------------------------------------------------------------------

class DominoScreen extends StatefulWidget {
  const DominoScreen({super.key});
  @override
  State<DominoScreen> createState() => _DominoScreenState();
}

class _DominoScreenState extends State<DominoScreen> {
  List<List<int>> _me = [];
  List<List<int>> _bot = [];
  List<List<int>> _boneyard = [];
  final List<List<int>> _board = [];
  int _left = -1, _right = -1;
  bool _myTurn = true;
  String _msg = 'دورك — العب قطعة';

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final all = <List<int>>[];
    for (int i = 0; i <= 6; i++) {
      for (int j = i; j <= 6; j++) {
        all.add([i, j]);
      }
    }
    all.shuffle(Random());
    _me = all.take(7).toList();
    _bot = all.skip(7).take(7).toList();
    _boneyard = all.skip(14).toList();
    _board.clear();
    _left = -1;
    _right = -1;
    _myTurn = true;
    _msg = 'دورك — العب قطعة';
  }

  bool _playable(List<int> t) =>
      _board.isEmpty ||
      t[0] == _left ||
      t[1] == _left ||
      t[0] == _right ||
      t[1] == _right;

  void _place(List<int> t) {
    if (_board.isEmpty) {
      _board.add([t[0], t[1]]);
      _left = t[0];
      _right = t[1];
      return;
    }
    if (t[0] == _left || t[1] == _left) {
      _board.insert(0, t[1] == _left ? [t[0], t[1]] : [t[1], t[0]]);
      _left = t[0] == _left ? t[1] : t[0];
    } else {
      _board.add(t[0] == _right ? [t[0], t[1]] : [t[1], t[0]]);
      _right = t[0] == _right ? t[1] : t[0];
    }
  }

  Future<void> _myMove(int idx) async {
    if (!_myTurn || idx >= _me.length) return;
    final t = _me[idx];
    if (!_playable(t)) {
      setState(() => _msg = 'القطعة دي مش بتنفع على الطرفين');
      return;
    }
    setState(() {
      _me.removeAt(idx);
      _place(t);
      _myTurn = false;
      _msg = 'دور البوت';
    });
    if (_me.isEmpty) {
      setState(() => _msg = 'كسبت!');
      return;
    }
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) _botMove();
  }

  void _botMove() {
    var played = false;
    for (var i = 0; i < _bot.length; i++) {
      if (_playable(_bot[i])) {
        final t = _bot.removeAt(i);
        setState(() => _place(t));
        played = true;
        break;
      }
    }
    if (!played) {
      while (_boneyard.isNotEmpty) {
        final t = _boneyard.removeLast();
        if (_playable(t)) {
          setState(() => _place(t));
          played = true;
          break;
        }
        _bot.add(t);
      }
    }
    if (!mounted) return;
    setState(() {
      _myTurn = true;
      _msg = _bot.isEmpty
          ? 'البوت كسب — جرب تاني'
          : (played ? 'دورك' : 'البوت عدى — دورك');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('دومينو'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(_deal),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text('البوت: ${_bot.length} قطعة',
                style: const TextStyle(color: kMuted, fontSize: 12)),
            const SizedBox(height: 8),
            Container(
              height: 70,
              width: double.infinity,
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: _board.map((t) => _face(t)).toList()),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(_msg, style: const TextStyle(color: kText, fontSize: 14)),
            const SizedBox(height: 10),
            Expanded(
              child: GridView.count(
                crossAxisCount: 4,
                childAspectRatio: 1.7,
                children: List.generate(_me.length, (i) {
                  final t = _me[i];
                  final ok = _playable(t) && _myTurn;
                  return InkWell(
                    onTap: ok ? () => _myMove(i) : null,
                    child: Opacity(opacity: ok ? 1 : 0.45, child: _face(t)),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _face(List<int> t) {
    return Container(
      margin: const EdgeInsets.all(3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: kCard2,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: kMuted.withValues(alpha: 0.3)),
      ),
      child: Text('${t[0]} | ${t[1]}',
          style: const TextStyle(color: kText, fontSize: 16)),
    );
  }
}
