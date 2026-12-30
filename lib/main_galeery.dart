import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'state/theme_controller.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/app_widgets.dart';
import 'ui/widgets/warning_card.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeController(),
      child: const _GalleryApp(),
    ),
  );
}

class _GalleryApp extends StatelessWidget {
  const _GalleryApp();

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    return MaterialApp(
      title: 'Vaultkit widgets',
      debugShowCheckedModeBanner: false,
      theme: VaultkitTheme.light(),
      darkTheme: VaultkitTheme.dark(),
      themeMode: theme.mode,
      home: const _Gallery(),
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery();
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final _pw = TextEditingController();

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(
      t,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Widget gallery'),
        actions: [
          Icon(theme.isDark ? Icons.dark_mode : Icons.light_mode),
          Switch(value: theme.isDark, onChanged: theme.setDark),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _title('3.4 Buttons'),
          AppFilledButton(label: 'Filled', onPressed: () {}),
          const SizedBox(height: 8),
          AppOutlinedButton(label: 'Outlined', onPressed: () {}),
          const SizedBox(height: 8),
          AppTextButton(label: 'Text', onPressed: () {}),
          const SizedBox(height: 8),
          AppDangerButton(label: 'Danger', onPressed: () {}),
          const SizedBox(height: 8),
          Row(
            children: [
              AppIconButton(icon: Icons.copy, onPressed: () {}),
              AppIconButton(icon: Icons.edit, onPressed: () {}),
            ],
          ),
          _title('3.5 Text fields'),
          const AppTextField(label: 'Default'),
          const SizedBox(height: 12),
          AppTextField(
            controller: _pw,
            label: 'Password (type to see strength)',
            isPassword: true,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          const AppTextField(
            label: 'Error',
            errorText: 'This field is required',
          ),
          _title('3.8 Password strength'),
          PasswordStrengthBar(
            strength: _pw.text.length < 6
                ? PasswordStrength.weak
                : _pw.text.length < 12
                ? PasswordStrength.medium
                : PasswordStrength.strong,
          ),
          _title('3.6 Entry card and chips'),
          EntryCard(
            title: 'GitHub',
            subtitle: 'sokpanha@email.com',
            onTap: () {},
            onCopy: () => showAppSnackBar(context, 'Password copied'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('All'),
                selected: true,
                onSelected: (_) {},
              ),
              FilterChip(
                label: const Text('Work'),
                selected: false,
                onSelected: (_) {},
              ),
            ],
          ),
          _title('3.9 Cards, snackbar, dialog, sheet'),
          const SecurityNoteCard(
            text: 'Your data is encrypted on this device only.',
          ),
          const SizedBox(height: 8),
          const WarningCard(
            text: 'If you forget the password, data cannot be recovered.',
          ),
          const SizedBox(height: 12),
          AppOutlinedButton(
            label: 'Show snackbar',
            onPressed: () =>
                showAppSnackBar(context, 'Hello from the snackbar'),
          ),
          const SizedBox(height: 8),
          AppOutlinedButton(
            label: 'Show confirm dialog',
            onPressed: () => showConfirmDialog(
              context,
              title: 'Delete entry?',
              message: 'This cannot be undone.',
              confirmLabel: 'Delete',
              isDanger: true,
            ),
          ),
          const SizedBox(height: 8),
          AppOutlinedButton(
            label: 'Show bottom sheet',
            onPressed: () => showAppBottomSheet<void>(
              context,
              const SizedBox(
                height: 120,
                child: Center(child: Text('Bottom sheet')),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
