import 'dart:math';

enum PasswordStrength { weak, medium, strong }

class PasswordGenerator {
  PasswordGenerator([Random? random]) : _random = random ?? Random.secure();
  final Random _random;

  static const _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _lower = 'abcdefghijklmnopqrstuvwxyz';
  static const _digits = '0123456789';
  static const _symbols = '!@#\$%^&*()-_=+[]{};:,.?';

  String generate({
    int length = 16,
    bool uppercase = true,
    bool lowercase = true,
    bool digits = true,
    bool symbols = true,
  }) {
    final sets = [
      if (uppercase) _upper,
      if (lowercase) _lower,
      if (digits) _digits,
      if (symbols) _symbols,
    ];
    if (sets.isEmpty) throw ArgumentError('Select at least one character type');
    if (length < 8 || length > 64) {
      throw ArgumentError('Length must be 8 to 64');
    }
    String pick(String s) => s[_random.nextInt(s.length)];
    final all = sets.join();
    // One from each selected set, then fill and shuffle.
    final chars = [for (final s in sets) pick(s)];
    while (chars.length < length) {
      chars.add(pick(all));
    }
    chars.shuffle(_random);
    return chars.join();
  }
}

PasswordStrength checkStrength(String p) {
  final types = [r'[A-Z]', r'[a-z]', r'[0-9]', r'[^A-Za-z0-9]']
      .where((r) => RegExp(r).hasMatch(p))
      .length;
  const common = ['password', '12345678', 'qwerty', '11111111'];
  if (p.length < 8 ||
      p.split('').toSet().length < 5 ||
      common.any(p.toLowerCase().contains)) {
    return PasswordStrength.weak;
  }
  if (p.length >= 12 && types >= 3) return PasswordStrength.strong;
  return types >= 2 ? PasswordStrength.medium : PasswordStrength.weak;
}
