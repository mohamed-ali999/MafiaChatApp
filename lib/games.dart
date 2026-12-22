import 'dart:math';

import 'package:flutter/material.dart';

import 'main.dart' show kCard, kCard2, kAccent, kText, kMuted;

/// ألعاب بتشتغل من غير سيرفر — نفس ألعاب الموقع اللي مش محتاجة خصم رصيد.
class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الألعاب')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _tile(
            context,
            emoji: '✊',
            name: 'حجر ورقة مقص',
            sub: 'ضد البوت — جولات متتالية',
            builder: (_) => const RpsScreen(),
          ),
          _tile(
            context,
            emoji: '🔢',
            name: 'سودوكو',
            sub: 'شبكة 9×9 — تحقق من الحل',
            builder: (_) => const SudokuScreen(),
          ),
          const SizedBox(height: 18),
          const Text(
            'الألعاب الأونلاين (شطرنج، دومينو، لودو، سلم وتعبان) محتاجة اللاعبين يكونوا في نفس الغرفة — دي في النسخة اللي بعدها.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context,
      {required String emoji,
      required String name,
      required String sub,
      required WidgetBuilder builder}) {
    return Padding(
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
                const Icon(Icons.chevron_left, color: kMuted),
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
