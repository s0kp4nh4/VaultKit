import 'package:material_ui/material_ui.dart';

/// Max content width on tablets and wide windows; the Figma frames are 390dp.
const double vaultMaxContentWidth = 480;

/// Centers [child] and caps its width so layouts stay readable on wide screens.
class VaultCentered extends StatelessWidget {
  const VaultCentered({
    super.key,
    required this.child,
    this.maxWidth = vaultMaxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Standard screen shell: optional 64dp top bar, body, optional bottom nav.
class VaultScaffold extends StatelessWidget {
  const VaultScaffold({
    super.key,
    this.topBar,
    required this.body,
    this.bottomNav,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget? topBar;
  final Widget body;
  final Widget? bottomNav;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        bottom: bottomNav == null,
        child: Column(
          children: [
            ?topBar,
            Expanded(child: body),
          ],
        ),
      ),
      bottomNavigationBar: bottomNav,
    );
  }
}

/// Scrollable, width-capped screen body. Keeps every form usable on short
/// screens and centered on tablets/desktop.
class VaultScrollBody extends StatelessWidget {
  const VaultScrollBody({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(16),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: VaultCentered(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}
