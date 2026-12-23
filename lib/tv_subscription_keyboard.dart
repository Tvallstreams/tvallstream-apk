import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TvSubscriptionKeyboard extends StatefulWidget {
  final String initial, title, confirm, cancel;
  const TvSubscriptionKeyboard({
    required this.initial,
    required this.title,
    required this.confirm,
    required this.cancel,
  });
  @override
  State<TvSubscriptionKeyboard> createState() => TvSubscriptionKeyboardState();
}

class TvSubscriptionKeyboardState extends State<TvSubscriptionKeyboard> {
  int mode = 0;

  List<List<String>> get rows => [
    '1234567890'.split(''),
    (mode == 2
            ? r'!@#$%^&*()'
            : mode == 1
            ? 'QWERTYUIOP'
            : 'qwertyuiop')
        .split(''),
    (mode == 2
            ? '-_+=:;/?[]'
            : mode == 1
            ? 'ASDFGHJKLÇ'
            : 'asdfghjklç')
        .split(''),
    (mode == 2
            ? r'{}<>~`|\",.'
            : mode == 1
            ? 'ZXCVBNM-.&'
            : 'zxcvbnm-.&')
        .split(''),
    ['ABC', 'abc', '#+=', '⌫', '␣', '×', '✓'],
  ];
  final FocusNode _focus = FocusNode();
  int r = 1, c = 0;
  late String value = widget.initial;
  bool _closing = false;
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _close([String? result]) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(result);
  }

  void _activate(String key) {
    if (_closing) return;
    if (key == 'ABC' || key == 'abc' || key == '#+=') {
      setState(() {
        mode = key == 'ABC'
            ? 1
            : key == 'abc'
            ? 0
            : 2;
      });
      return;
    }
    if (key == '✓') {
      _close(value);
      return;
    }
    setState(() {
      if (key == '×') {
        value = '';
      } else if (key == '⌫') {
        if (value.isNotEmpty)
          value = String.fromCharCodes(
            value.runes.take(value.runes.length - 1),
          );
      } else {
        value += key == '␣' ? ' ' : key;
      }
    });
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
      if (event is KeyDownEvent) _close();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.gameButtonA ||
        k == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) _activate(rows[r][c]);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.arrowDown) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        setState(() {
          if (k == LogicalKeyboardKey.arrowLeft)
            c = (c - 1).clamp(0, rows[r].length - 1).toInt();
          if (k == LogicalKeyboardKey.arrowRight)
            c = (c + 1).clamp(0, rows[r].length - 1).toInt();
          if (k == LogicalKeyboardKey.arrowUp ||
              k == LogicalKeyboardKey.arrowDown) {
            final old = rows[r].length;
            r = (r + (k == LogicalKeyboardKey.arrowUp ? -1 : 1))
                .clamp(0, rows.length - 1)
                .toInt();
            c = ((c + 0.5) * rows[r].length / old)
                .floor()
                .clamp(0, rows[r].length - 1)
                .toInt();
          }
        });
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFF0C778);
    const lineGold = Color(0xFFB48B4A);
    const focusGold = Color(0xFFFFDF88);
    const focusText = Color(0xFFFFE0A0);
    return Dialog(
      backgroundColor: const Color(0xFF080808),
      insetPadding: const EdgeInsets.all(12),
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _key,
        child: SizedBox(
          width: 620,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(color: gold, fontSize: 18),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    value.isEmpty ? '…' : value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 20, color: focusText),
                  ),
                ),
                for (int y = 0; y < rows.length; y++)
                  Row(
                    children: [
                      for (int x = 0; x < rows[y].length; x++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  r = y;
                                  c = x;
                                });
                                _activate(rows[y][x]);
                              },
                              child: Container(
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: r == y && c == x
                                      ? const Color(0xFF24211B)
                                      : const Color(0xFF171717),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: r == y && c == x
                                        ? focusGold
                                        : lineGold,
                                    width: r == y && c == x ? 2 : 1,
                                  ),
                                ),
                                child: Text(
                                  rows[y][x] == '✓'
                                      ? widget.confirm
                                      : rows[y][x],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: r == y && c == x ? focusText : gold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                GestureDetector(
                  onTap: () => _close(),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'BACK · ${widget.cancel}',
                      style: const TextStyle(color: gold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
