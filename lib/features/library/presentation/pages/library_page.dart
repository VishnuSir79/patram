import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/widgets/app_search_bar.dart';
import 'package:patram/core/widgets/empty_state.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/section_header.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({required this.onScanDocument, super.key});

  final VoidCallback onScanDocument;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _searchFocusNode = FocusNode();

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PatramScaffold(
      appBar: PatramAppBar(
        title: 'Patram',
        actions: [
          IconButton(
            tooltip: 'Search documents',
            onPressed: _searchFocusNode.requestFocus,
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => _showSettings(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.hero,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSearchBar(
            hintText: 'Search your documents',
            semanticLabel: 'Search documents',
            focusNode: _searchFocusNode,
          ),
          const Expanded(
            child: EmptyState(
              icon: Icons.description_outlined,
              title: 'No documents yet',
              message:
                  'Scan a document to make it searchable and keep it on this device.',
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onScanDocument,
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text('Scan Document'),
      ),
    );
  }

  Future<void> _showSettings(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xs,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'Settings'),
                const SizedBox(height: AppSpacing.xl),
                const _SettingSummary(
                  icon: Icons.lock_outline_rounded,
                  title: 'Storage',
                  value: 'Local only',
                ),
                const SizedBox(height: AppSpacing.sm),
                const _SettingSummary(
                  icon: Icons.contrast_rounded,
                  title: 'Appearance',
                  value: 'Follows device settings',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingSummary extends StatelessWidget {
  const _SettingSummary({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.bodyLarge),
                const SizedBox(height: AppSpacing.xxs),
                Text(value, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
