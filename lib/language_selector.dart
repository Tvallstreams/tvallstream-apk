// language_selector.dart - BUILD 228 WINDOWS

import 'package:flutter/material.dart';
import 'language_controller.dart';

class LanguageSelector extends StatelessWidget {
  const LanguageSelector({super.key});

  static const gold = Color(0xFFFFD700);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: languageController,
      builder: (context, child) {
        return PopupMenuButton<String>(
          tooltip: 'Language / Idioma',
          color: const Color(0xFF1A1A1A),
          initialValue: languageController.language,
          onSelected: (value) async {
            try {
              await languageController.setLanguage(value);
            } catch (_) {
              if (!context.mounted) return;

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Unable to save language.',
                  ),
                ),
              );
            }
          },
          itemBuilder: (context) {
            return LanguageController.languages.entries
                .map(
                  (entry) => PopupMenuItem<String>(
                    value: entry.key,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.value,
                            style: TextStyle(
                              color: entry.key ==
                                      languageController.language
                                  ? gold
                                  : Colors.white,
                            ),
                          ),
                        ),
                        if (entry.key ==
                            languageController.language)
                          const Icon(
                            Icons.check,
                            color: gold,
                            size: 20,
                          ),
                      ],
                    ),
                  ),
                )
                .toList();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF25200F),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF92752D),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.language,
                  color: gold,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  languageController.language
                      .replaceAll('_', '-')
                      .toUpperCase(),
                  style: const TextStyle(
                    color: gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  color: gold,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
