import 'package:flutter/material.dart';

class Palette extends ThemeExtension<Palette> {
  final Color background,
      surface,
      primary,
      textPrimary,
      textSecondary,
      border,
      success,
      error,
      warning;
  const Palette(
    this.background,
    this.surface,
    this.primary,
    this.textPrimary,
    this.textSecondary,
    this.border,
    this.success,
    this.error,
    this.warning,
  );
  @override
  Palette copyWith() => this;
  @override
  Palette lerp(Palette? other, double t) => t < .5 ? this : other ?? this;
}

extension ColorsOf on BuildContext {
  Palette get colors => Theme.of(this).extension<Palette>()!;
}

class AppTheme {
  static const light = Palette(
    Color(0xfff4f3f9),
    Colors.white,
    Color(0xff1d63dc),
    Color(0xff171625),
    Color(0xff5a586e),
    Color(0xffe2e0ee),
    Color(0xff13503c),
    Color(0xffb4271f),
    Color(0xffa15a00),
  );
  static const night = Palette(
    Color(0xff12111d),
    Color(0xff201f30),
    Color(0xff6aa9ff),
    Color(0xfff4f3fa),
    Color(0xffcbc8de),
    Color(0xff3c3952),
    Color(0xff80e3b5),
    Color(0xffffa39d),
    Color(0xffffce78),
  );
  static ThemeData make(bool dark) {
    final c = dark ? night : light;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c.border),
    );
    return ThemeData(
      fontFamily: 'Lato',
      fontFamilyFallback: const ['Malayalam'],
      scaffoldBackgroundColor: c.background,
      extensions: [c],
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: light.primary,
            brightness: dark ? Brightness.dark : Brightness.light,
          ).copyWith(
            primary: c.primary,
            surface: c.surface,
            onSurface: c.textPrimary,
            outlineVariant: c.border,
            error: c.error,
          ),
      appBarTheme: AppBarThemeData(
        backgroundColor: c.background,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: c.textPrimary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 44),
          textStyle: const TextStyle(
            fontFamily: 'Lato',
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.background,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: border,
        enabledBorder: border,
      ),
      dividerTheme: DividerThemeData(color: c.border),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: c.border),
      ),
    );
  }
}
