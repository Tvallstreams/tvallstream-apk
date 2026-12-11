// pin_dialog.dart - BUILD 245 ANDROID
// TVAllstream - Remote-friendly PIN keyboard.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'parental_control.dart';

Future<String?> showPinDialog(
  BuildContext context, {
  String? title,
  bool verify = true,
}) async {
  if (verify) {
    await ParentalControl.instance.load();
  }

  if (!context.mounted) return null;

  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PinDialog(
      title: title,
      verify: verify,
    ),
  );
}

class PinDialog extends StatefulWidget {
  final String? title;
  final bool verify;

  const PinDialog({
    super.key,
    this.title,
    this.verify = true,
  });

  @override
  State<PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<PinDialog> {
  static const gold = Color(0xFFFFD700);

  static const keys = [
    '1', '2', '3',
    '4', '5', '6',
    '7', '8', '9',
    '⌫', '0', 'OK',
    'CANCEL',
  ];

  final FocusNode _focus = FocusNode();

  String _pin = '';
  String _error = '';

  int _selected = 0;

  bool _busy = false;
  bool _closing = false;

  List<String> get _labels {
    switch (Localizations.localeOf(context).languageCode) {
      case 'pt':
        return [
          'INTRODUZIR PIN',
          'PIN incorreto',
          'Tenta novamente dentro de um minuto',
          'CANCELAR',
          'Não foi possível validar o PIN',
        ];
      case 'es':
        return [
          'INTRODUCIR PIN',
          'PIN incorrecto',
          'Inténtalo de nuevo en un minuto',
          'CANCELAR',
          'No se pudo validar el PIN',
        ];
      case 'fr':
        return [
          'SAISIR LE PIN',
          'PIN incorrect',
          'Réessayez dans une minute',
          'ANNULER',
          'Impossible de vérifier le PIN',
        ];
      case 'de':
        return [
          'PIN EINGEBEN',
          'Falsche PIN',
          'In einer Minute erneut versuchen',
          'ABBRECHEN',
          'PIN konnte nicht geprüft werden',
        ];
      case 'it':
        return [
          'INSERISCI PIN',
          'PIN errato',
          'Riprova tra un minuto',
          'ANNULLA',
          'Impossibile verificare il PIN',
        ];
      case 'nl':
        return [
          'PIN INVOEREN',
          'Onjuiste PIN',
          'Probeer het over een minuut opnieuw',
          'ANNULEREN',
          'PIN kon niet worden gecontroleerd',
        ];
      default:
        return [
          'ENTER PIN CODE',
          'Incorrect PIN',
          'Try again in one minute',
          'CANCEL',
          'Unable to verify PIN',
        ];
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _close([String? result]) {
    if (_closing || !mounted) return;

    _closing = true;
    Navigator.of(context).pop(result);
  }

  Future<void> _submit() async {
    if (_busy || _closing || _pin.length != 4) return;

    if (!widget.verify) {
      _close(_pin);
      return;
    }

    final parental = ParentalControl.instance;

    if (parental.temporarilyLocked) {
      setState(() {
        _pin = '';
        _error = _labels[2];
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = '';
    });

    try {
      final valid = await parental.verifyPin(_pin);

      if (!mounted || _closing) return;

      if (valid) {
        _close(_pin);
        return;
      }

      setState(() {
        _pin = '';
        _error = parental.temporarilyLocked
            ? _labels[2]
            : _labels[1];
      });
    } catch (_) {
      if (!mounted || _closing) return;

      setState(() {
        _pin = '';
        _error = _labels[4];
      });
    } finally {
      if (mounted && !_closing) {
        setState(() => _busy = false);
      }
    }
  }

  void _activate(String key) {
    if (_busy || _closing) return;

    if (key == 'CANCEL') {
      _close();
      return;
    }

    if (key == 'OK') {
      _submit();
      return;
    }

    setState(() {
      _error = '';

      if (key == '⌫') {
        if (_pin.isNotEmpty) {
          _pin = _pin.substring(0, _pin.length - 1);
        }
      } else if (_pin.length < 4 &&
          RegExp(r'^[0-9]$').hasMatch(key)) {
        _pin += key;
      }
    });
  }

  KeyEventResult _onKey(
    FocusNode node,
    KeyEvent event,
  ) {
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.goBack) {
      if (event is KeyDownEvent && !_busy) {
        _close();
      }

      return KeyEventResult.handled;
    }

    if (_busy || _closing) {
      return KeyEventResult.handled;
    }

    if (event is! KeyDownEvent &&
        event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA) {
      if (event is KeyDownEvent) {
        _activate(keys[_selected]);
      }

      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.backspace) {
      _activate('⌫');
      return KeyEventResult.handled;
    }

    final character = event.character;

    if (character != null &&
        RegExp(r'^[0-9]$').hasMatch(character)) {
      if (event is KeyDownEvent) {
        _activate(character);
      }

      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      setState(() {
        if (key == LogicalKeyboardKey.arrowLeft &&
            _selected < 12 &&
            _selected % 3 > 0) {
          _selected--;
        } else if (
            key == LogicalKeyboardKey.arrowRight &&
            _selected < 12 &&
            _selected % 3 < 2) {
          _selected++;
        } else if (
            key == LogicalKeyboardKey.arrowUp) {
          if (_selected == 12) {
            _selected = 10;
          } else if (_selected >= 3) {
            _selected -= 3;
          }
        } else if (
            key == LogicalKeyboardKey.arrowDown) {
          if (_selected >= 9) {
            _selected = 12;
          } else {
            _selected += 3;
          }
        }
      });

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  Widget _keyButton(int index) {
    final selected = _selected == index;
    final key = keys[index];

    final label = key == 'CANCEL'
        ? _labels[3]
        : key;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _busy
          ? null
          : () {
              setState(() => _selected = index);
              _activate(key);
            },
      child: Container(
        height: 42,
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? gold
              : const Color(0xFF252525),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? Colors.white
                : const Color(0xFF665522),
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : gold,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        backgroundColor: const Color(0xFF101010),
        insetPadding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: gold),
        ),
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    color: gold,
                    size: 30,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.title ?? _labels[0],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: gold,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < 4; i++)
                        Padding(
                          padding:
                              const EdgeInsets.all(6),
                          child: Icon(
                            i < _pin.length
                                ? Icons.circle
                                : Icons.circle_outlined,
                            color: gold,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                  if (_error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(5),
                      child: Text(
                        _error,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (_busy)
                    const LinearProgressIndicator(
                      color: gold,
                    ),
                  const SizedBox(height: 6),
                  for (int row = 0; row < 4; row++)
                    Row(
                      children: [
                        for (int col = 0; col < 3; col++)
                          Expanded(
                            child: _keyButton(
                              row * 3 + col,
                            ),
                          ),
                      ],
                    ),
                  _keyButton(12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
