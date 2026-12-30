# Vaultkit UI rules
- Flutter app. Import package:material_ui/material_ui.dart, not flutter/material.dart.
- UI code goes in lib/ui/ (screens/, widgets/, theme/).
- Reuse existing colors, text styles and widgets before making new ones.
- Icons: material_symbols_icons (rounded).
- Do not edit lib/core, lib/state or lib/main.dart without asking.
- Do not draw the phone status bar or gesture bar.
- Run flutter analyze after changes and fix the errors.
