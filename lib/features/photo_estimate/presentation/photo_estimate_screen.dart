import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/id_generator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/core/utils/user_image_storage.dart';
import 'package:opennutritracker/features/add_meal/presentation/log_tray.dart';
import 'package:opennutritracker/features/add_meal/util/meal_photo_encoder.dart';
import 'package:opennutritracker/features/edit_meal/presentation/bloc/edit_meal_bloc.dart';
import 'package:opennutritracker/features/edit_meal/presentation/edit_meal_screen.dart';
import 'package:opennutritracker/features/photo_estimate/data/food_estimate_api.dart';
import 'package:opennutritracker/features/photo_estimate/domain/food_estimate.dart';
import 'package:opennutritracker/generated/l10n.dart';

class PhotoEstimateScreenArguments {
  final DateTime day;
  final IntakeTypeEntity intakeType;
  final bool usesImperialUnits;
  final LogTray? logTray;

  const PhotoEstimateScreenArguments({
    required this.day,
    required this.intakeType,
    required this.usesImperialUnits,
    this.logTray,
  });
}

/// "Photo + description": a food without a barcode, estimated by Claude
/// through the user's own Supabase Edge Function, then reviewed in the
/// custom-meal form and saved as one of the user's own foods.
class PhotoEstimateScreen extends StatefulWidget {
  final PhotoEstimateScreenArguments args;
  final FoodEstimateApi? api;

  const PhotoEstimateScreen({super.key, required this.args, this.api});

  @override
  State<PhotoEstimateScreen> createState() => _PhotoEstimateScreenState();
}

class _PhotoEstimateScreenState extends State<PhotoEstimateScreen> {
  final _log = Logger('PhotoEstimateScreen');
  late final FoodEstimateApi _api = widget.api ?? FoodEstimateApi();
  final _descriptionController = TextEditingController();

  /// The picker's temporary copy of the photo. Deleted when the screen
  /// closes; kept until then so it can become the saved food's picture.
  String? _photoPath;
  bool _loading = false;
  FoodEstimate? _estimate;
  String? _error;

  @override
  void dispose() {
    _descriptionController.dispose();
    _discardPhoto(_photoPath);
    super.dispose();
  }

  void _discardPhoto(String? path) {
    if (path == null) return;
    File(path).delete().catchError((_) => File(path));
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null || !mounted) return;
      _discardPhoto(_photoPath);
      setState(() {
        _photoPath = picked.path;
        _estimate = null;
        _error = null;
      });
    } catch (e, st) {
      _log.warning('Picking a photo failed', e, st);
    }
  }

  bool get _canEstimate =>
      !_loading &&
      (_photoPath != null || _descriptionController.text.trim().isNotEmpty);

  Future<void> _onEstimate() async {
    FocusScope.of(context).unfocus();
    final s = S.of(context);
    final language = Localizations.localeOf(context).languageCode;
    setState(() {
      _loading = true;
      _error = null;
      _estimate = null;
    });
    try {
      final path = _photoPath;
      final photo = path == null
          ? null
          : await MealPhotoEncoder.encode(path, format: MealPhotoFormat.webp);
      if (path != null && photo == null) {
        throw const FoodEstimateException(FoodEstimateFailure.failed);
      }
      final estimate = await _api.estimate(
        photo: photo,
        description: _descriptionController.text.trim(),
        language: language,
      );
      if (!mounted) return;
      setState(() {
        _estimate = estimate;
        if (estimate == null) _error = s.photoEstimateNoFood;
      });
    } on FoodEstimateException catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(s, e.failure));
    } catch (e, st) {
      _log.warning('Estimate failed', e, st);
      if (!mounted) return;
      setState(() => _error = s.photoEstimateErrorFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(S s, FoodEstimateFailure failure) => switch (failure) {
    FoodEstimateFailure.notConfigured => s.photoEstimateErrorNotConfigured,
    FoodEstimateFailure.network => s.photoEstimateErrorNetwork,
    FoodEstimateFailure.unauthorized => s.photoEstimateErrorUnauthorized,
    FoodEstimateFailure.anthropicKey => s.photoEstimateErrorAnthropicKey,
    FoodEstimateFailure.billing => s.photoEstimateErrorBilling,
    FoodEstimateFailure.failed => s.photoEstimateErrorFailed,
  };

  Future<void> _onReview() async {
    final estimate = _estimate;
    if (estimate == null) return;
    final s = S.of(context);
    final code = IdGenerator.getUniqueID();
    String? imagePath;
    final path = _photoPath;
    if (path != null) {
      try {
        imagePath = await UserImageStorage.importFrom(
          kind: UserImageKind.meal,
          ownerId: code,
          sourcePath: path,
        );
      } catch (e, st) {
        // The food is worth saving without its picture.
        _log.warning('Keeping the photo failed', e, st);
      }
    }
    final meal = estimate.toMealEntity(code: code, localImagePath: imagePath);
    if (!mounted) return;
    final note = s.photoEstimateEditNote(
      _fmt(estimate.energyKcal.estimate),
      _fmt(estimate.energyKcal.low),
      _fmt(estimate.energyKcal.high),
      _fmt(estimate.weightGrams.estimate),
    );
    Navigator.of(context).pushNamed(
      NavigationOptions.editMealRoute,
      arguments: EditMealScreenArguments(
        widget.args.day,
        meal,
        widget.args.intakeType,
        widget.args.usesImperialUnits,
        logTray: widget.args.logTray,
        initialFormMode: CustomMealFormMode.advanced,
        prefillNote: note,
      ),
    );
  }

  static String _fmt(double value) => value >= 10
      ? value.round().toString()
      : value.toStringAsFixed(1).replaceAll('.0', '');

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.photoEstimateTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Dimens.spacing16),
          children: [
            Text(s.photoEstimateIntro, style: theme.textTheme.bodyMedium),
            const SizedBox(height: Dimens.spacing16),
            _buildPhoto(context),
            const SizedBox(height: Dimens.spacing16),
            Semantics(
              identifier: 'photo-estimate-description',
              child: TextField(
                controller: _descriptionController,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: s.photoEstimateDescriptionLabel,
                  hintText: s.photoEstimateDescriptionHint,
                  border: const OutlineInputBorder(
                    borderRadius: Dimens.borderRadiusM,
                  ),
                ),
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            Semantics(
              identifier: 'photo-estimate-submit',
              child: FilledButton.icon(
                onPressed: _canEstimate ? _onEstimate : null,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(s.photoEstimateButton),
              ),
            ),
            const SizedBox(height: Dimens.spacing16),
            if (_loading)
              Row(
                children: [
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  const SizedBox(width: Dimens.spacing12),
                  Expanded(child: Text(s.photoEstimateRunning)),
                ],
              ),
            if (_error != null)
              Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            if (_estimate != null) _buildResult(context, _estimate!),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoto(BuildContext context) {
    final s = S.of(context);
    final path = _photoPath;
    final buttons = Row(
      children: [
        Expanded(
          child: Semantics(
            identifier: 'photo-estimate-camera',
            child: OutlinedButton.icon(
              onPressed: _loading ? null : () => _pick(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(
                path == null
                    ? s.photoEstimateCameraLabel
                    : s.photoEstimateChangePhotoLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(width: Dimens.spacing12),
        Expanded(
          child: Semantics(
            identifier: 'photo-estimate-gallery',
            child: OutlinedButton.icon(
              onPressed: _loading ? null : () => _pick(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                s.photoEstimateGalleryLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
    if (path == null) return buttons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: Dimens.borderRadiusM,
          child: Image.file(File(path), height: 220, fit: BoxFit.cover),
        ),
        const SizedBox(height: Dimens.spacing8),
        buttons,
      ],
    );
  }

  Widget _buildResult(BuildContext context, FoodEstimate estimate) {
    final s = S.of(context);
    final theme = Theme.of(context);
    String range(EstimateRange r, String unit) => s.photoEstimateRangeValue(
      _fmt(r.estimate),
      unit,
      _fmt(r.low),
      _fmt(r.high),
    );
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: Dimens.spacing12),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
    final confidence = switch (estimate.confidence) {
      EstimateConfidence.low => s.photoEstimateConfidenceLow,
      EstimateConfidence.medium => s.photoEstimateConfidenceMedium,
      EstimateConfidence.high => s.photoEstimateConfidenceHigh,
    };
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(Dimens.spacing16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              estimate.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: Dimens.spacing8),
            row(s.photoEstimateWeightLabel, range(estimate.weightGrams, 'g')),
            row(s.kcalLabel, range(estimate.energyKcal, s.kcalLabel)),
            row(s.proteinLabel, range(estimate.proteinGrams, 'g')),
            row(s.carbsLabel, range(estimate.carbsGrams, 'g')),
            row(s.fatLabel, range(estimate.fatGrams, 'g')),
            const SizedBox(height: Dimens.spacing8),
            Text(confidence, style: theme.textTheme.labelMedium),
            if (estimate.reasoning.isNotEmpty) ...[
              const SizedBox(height: Dimens.spacing4),
              Text(estimate.reasoning, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: Dimens.spacing16),
            Semantics(
              identifier: 'photo-estimate-review',
              child: FilledButton(
                onPressed: _onReview,
                child: Text(s.photoEstimateReviewButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
