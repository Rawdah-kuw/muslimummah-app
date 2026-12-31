import 'package:flutter/material.dart';
import '../app_state.dart';
import '../theme.dart';

/// Shown once, on the first launch of a phone that is not set to Arabic.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget button(String label, String lang, TextDirection dir) => SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.sage600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => AppState.I.setLang(lang),
            child: Text(label,
                textDirection: dir,
                style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
          ),
        );
    const title = TextStyle(
        fontFamily: 'Tajawal', fontSize: 22, fontWeight: FontWeight.w700);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Choose your language',
                    textAlign: TextAlign.center, style: title),
                const SizedBox(height: 6),
                const Text('اختر اللغة',
                    textDirection: TextDirection.rtl, style: title),
                const SizedBox(height: 28),
                button('English', 'en', TextDirection.ltr),
                const SizedBox(height: 14),
                button('العربية', 'ar', TextDirection.rtl),
                const SizedBox(height: 18),
                Text(
                  'You can change it any time from the top bar.\nتقدر تغيّرها أي وقت من أعلى الشاشة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.7,
                      fontFamily: 'Tajawal',
                      color: softText(context, 0.6)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
