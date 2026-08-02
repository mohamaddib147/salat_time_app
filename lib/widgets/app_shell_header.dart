import 'package:flutter/material.dart';
import 'brand_marks.dart';

/// Persistent header shown above every top-level tab: logo mark + wordmark,
/// search icon, profile/account icon. Matches the shared row present on
/// every Stitch mockup.
class AppShellHeader extends StatelessWidget {
  final VoidCallback onSearchTap;
  final VoidCallback onProfileTap;

  const AppShellHeader({
    super.key,
    required this.onSearchTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: Row(
          children: [
            const AppLogoMark(size: 32),
            const SizedBox(width: 10),
            Text(
              'Salat Time',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: 'Search',
              onPressed: onSearchTap,
            ),
            const SizedBox(width: 4),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: onProfileTap,
              child: CircleAvatar(
                radius: 16,
                backgroundColor: colorScheme.primary,
                child: Icon(Icons.person, size: 18, color: colorScheme.onPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The large H1-style heading each tab shows below the shared header
/// (e.g. "Prayer", "Surah List", "Calendar").
class ScreenTitle extends StatelessWidget {
  final String title;

  const ScreenTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
