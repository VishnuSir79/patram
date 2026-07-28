import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';

/// Final A4 preview before the existing PDF export workflow.
class SmartIdPreviewPage extends ConsumerWidget {
  /// Creates the preview page.
  const SmartIdPreviewPage({
    required this.onBack,
    required this.onExport,
    super.key,
  });

  /// Returns to side review.
  final VoidCallback onBack;

  /// Hands the approved composition to the PDF engine.
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(smartIdControllerProvider);
    final composition = state.composition;
    final session = state.session;
    if (composition == null || session == null) {
      return PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'A4 Preview',
            hindi: 'A4 पूर्वावलोकन',
          ),
        ),
        body: ErrorView(
          title: context.patramText(
            english: 'Preview unavailable',
            hindi: 'पूर्वावलोकन उपलब्ध नहीं है',
          ),
          message: context.patramText(
            english: 'Return to review and prepare the A4 layout again.',
            hindi: 'समीक्षा पर लौटें और A4 लेआउट फिर से तैयार करें।',
          ),
          retryLabel: context.patramText(
            english: 'Back to Review',
            hindi: 'समीक्षा पर लौटें',
          ),
          onRetry: onBack,
        ),
      );
    }
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'A4 Preview',
          hindi: 'A4 पूर्वावलोकन',
        ),
      ),
      constrainBody: false,
      contentPadding: const EdgeInsets.all(AppSpacing.none),
      bottomNavigationBar: Material(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                SecondaryButton(
                  label: context.patramText(
                    english: 'Back to Edit',
                    hindi: 'संपादन पर लौटें',
                  ),
                  icon: Icons.edit_outlined,
                  expand: false,
                  onPressed: onBack,
                ),
                PrimaryButton(
                  label: context.patramText(
                    english: 'Export PDF',
                    hindi: 'PDF एक्सपोर्ट करें',
                  ),
                  semanticLabel: context.patramText(
                    english: 'Export approved Smart ID A4 PDF',
                    hindi: 'स्वीकृत स्मार्ट आईडी A4 PDF एक्सपोर्ट करें',
                  ),
                  icon: Icons.picture_as_pdf_outlined,
                  expand: false,
                  onPressed: onExport,
                ),
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          Text(
            context.patramText(
              english:
                  '${session.specification.label} · ${session.orderedCaptures.length} ${session.orderedCaptures.length == 1 ? 'side' : 'sides'} · ${session.marginMillimeters.round()} mm margin',
              hindi:
                  '${session.specification.label} · ${session.orderedCaptures.length} भाग · ${session.marginMillimeters.round()} मिमी मार्जिन',
            ),
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: AspectRatio(
              aspectRatio: composition.image.aspectRatio,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  child: SessionImageView(
                    image: composition.image,
                    variant: SessionImageVariant.preview,
                    quarterTurns: 0,
                    semanticLabel: context.patramText(
                      english:
                          'A4 preview containing ${session.orderedCaptures.length} ID sides',
                      hindi:
                          '${session.orderedCaptures.length} आईडी भागों वाला A4 पूर्वावलोकन',
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            context.patramText(
              english:
                  'The PDF is generated locally. Sharing or printing creates a copy outside Patram’s protection.',
              hindi:
                  'PDF आपके डिवाइस पर बनती है। शेयर या प्रिंट करने पर उसकी एक प्रति पत्रम् की सुरक्षा से बाहर बनती है।',
            ),
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
