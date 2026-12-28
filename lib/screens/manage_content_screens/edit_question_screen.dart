import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:leerlus/l10n/app_localizations.dart';
import 'package:leerlus/data/database/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:leerlus/models/answer_configs.dart' show ExternalConfig, FlashcardConfig, ImageClickConfig, MapRegionConfig, MultipleChoiceConfig, SetConfig, SortingConfig, TypedAnswerConfig;
import 'package:leerlus/services/question_service.dart';
import 'package:leerlus/services/srs_service.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'package:leerlus/utils/text_field_selection_fix.dart';
import 'package:leerlus/models/media_kind.dart';
import 'package:leerlus/widgets/media_attachment_button.dart';
import 'package:leerlus/widgets/image_picker_field.dart';
import 'package:leerlus/widgets/screen_shortcuts.dart';
import 'package:leerlus/widgets/unsaved_changes_guard.dart';
import 'package:leerlus/models/occlusion_data.dart' show OcclusionData, OcclusionImageEntry;
import 'edit_question/answer_type_selector.dart';
import 'edit_question/multiple_choice_section.dart';
import 'edit_question/typed_answer_section.dart';
import 'edit_question/image_click_section.dart';
import 'edit_question/flashcard_section.dart';
import 'edit_question/sorting_section.dart';
import 'edit_question/set_section.dart';
import 'edit_question/external_section.dart';
import 'edit_question/map_region_section.dart';
import 'edit_question/occlusion_section.dart';

class EditQuestionScreen extends StatefulWidget {
  final String quizId;
  final AppDatabase db;
  final Question? question; // null = add mode

  const EditQuestionScreen({
    super.key,
    required this.quizId,
    required this.db,
    this.question,
  });

  bool get isEditing => question != null;

  @override
  State<EditQuestionScreen> createState() => _EditQuestionScreenState();
}

class _EditQuestionScreenState extends State<EditQuestionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pickerKey = GlobalKey<ImagePickerFieldState>();
  late final TextEditingController _questionController;
  late final TextEditingController _explanationController;
  late String _answerType;
  late String? _imagePath;
  bool _isDirty = false;

  late final List<TextEditingController> _optionControllers;
  late Set<int> _correctIndices;
  bool _multipleCorrectEnabled = false;
  bool _showCorrectCount = false;

  late final List<TextEditingController> _acceptedAnswerControllers;

  late List<String> _imagePathVariants;
  final Set<String> _pendingVariantSources = {};


  // Polygons in normalized (0 to 1) coordinates.
  List<List<Offset>> _selectedImageAreas = [];

  late final TextEditingController _flashcardFrontTextController;
  late final TextEditingController _flashcardBackTextController;
  // All of one media kind; one is picked at random per showing.
  final List<String> _flashcardFrontMedia = [];
  final List<String> _flashcardBackMedia = [];
  // Source paths, copied into storage on save.
  final Set<String> _flashcardPendingSources = {};
  // Not editable here; kept so saving does not drop it.
  bool _flashcardRandomizeSides = false;

  /// The side's occlusion belongs to its first attachment.
  String? get _flashcardFrontImagePath =>
      _flashcardFrontMedia.isEmpty ? null : _flashcardFrontMedia.first;
  String? get _flashcardBackImagePath =>
      _flashcardBackMedia.isEmpty ? null : _flashcardBackMedia.first;

  late final List<TextEditingController> _sortingControllers;
  bool _sortingShowPreFilled = true;
  bool _sortingManualAddItems = false;

  late final List<TextEditingController> _setControllers;

  late final TextEditingController _externalUrlController;
  late final TextEditingController _externalAppController;
  late final TextEditingController _externalItemCountController;
  late Set<String> _externalAppPlatforms;

  // Whether the image is a source path, not yet copied into storage.
  bool _imageClickImagePending = false;

  // The map itself (_imagePath) comes from a pack and is not editable.
  String _mapRegionId = '';
  // Kept as imported.
  String? _mapRegionLayer;

  // Keyed by image path, or 'front'/'back' for flashcards. Stored as
  // {"v":2,"perImage":{...}}.
  Map<String, OcclusionData> _occlusionDataByImage = {};

  // Edit mode only, for orphan detection on save.
  late final Set<String> _originalImagePaths;

  // Focus nodes, kept in sync with the controller lists.
  late final FocusNode _questionFocusNode;

  // The explanation shows one line until focused, then grows.
  late final FocusNode _explanationFocusNode;
  late final List<FocusNode> _optionFocusNodes;
  late final List<FocusNode> _acceptedAnswerFocusNodes;
  late final List<FocusNode> _sortingFocusNodes;
  late final List<FocusNode> _setFocusNodes;
  late final FocusNode _flashcardFrontFocusNode;
  late final FocusNode _flashcardBackFocusNode;

  bool get _hasChanges => _isDirty;

  /// Empty when the answer type has no occlusion.
  List<OcclusionImageEntry> get _occlusionImages {
    final l10n = AppLocalizations.of(context);
    if (_answerType == 'imageClick' || _answerType == 'mapRegion') return [];
    if (_answerType == 'flashcard') {
      return [
        if (_flashcardFrontImagePath?.isNotEmpty == true &&
            mediaKindOf(_flashcardFrontImagePath!).isImage)
          OcclusionImageEntry(key: 'front', label: l10n.flashcardFront, imagePath: _flashcardFrontImagePath!),
        if (_flashcardBackImagePath?.isNotEmpty == true &&
            mediaKindOf(_flashcardBackImagePath!).isImage)
          OcclusionImageEntry(key: 'back', label: l10n.flashcardBack, imagePath: _flashcardBackImagePath!),
      ];
    }
    // Occlusion needs a still picture.
    final images =
        _imagePathVariants.where((p) => mediaKindOf(p).isImage).toList();
    return images.asMap().entries.map((e) => OcclusionImageEntry(
      key: e.value,
      label: images.length == 1
          ? l10n.occlusionImageLabel
          : l10n.occlusionImageLabelNumbered(e.key + 1),
      imagePath: e.value,
    )).toList();
  }

  /// Whether a side has occlusion and other attachments that show without it.
  bool get _flashcardOcclusionSkipsVariants {
    if (_answerType != 'flashcard') return false;
    bool skips(String key, List<String> media) =>
        media.length > 1 && !(_occlusionDataByImage[key]?.isEmpty ?? true);
    return skips('front', _flashcardFrontMedia) ||
        skips('back', _flashcardBackMedia);
  }

  void _markDirty() {
    if (!_isDirty) setState(() => _isDirty = true);
  }

  /// Marks the form dirty only on text changes. A controller also notifies on
  /// selection changes, such as when a field gains focus.
  void _addTextDirtyListener(TextEditingController c) {
    var lastText = c.text;
    c.addListener(() {
      if (c.text == lastText) return;
      lastText = c.text;
      _markDirty();
    });
  }

  @override
  void initState() {
    super.initState();
    final q = widget.question;

    _answerType = q?.answerType ?? 'flashcard';
    _imagePath = q?.imagePath;
    _questionController = TextEditingController(text: q?.questionText ?? '');
    _explanationController =
        TextEditingController(text: q?.explanation ?? '');

    ExternalConfig? externalConfig;
    if (q != null) {
      Map<String, dynamic> config;
      try {
        config = jsonDecode(q.answerConfig) as Map<String, dynamic>;
      } catch (_) {
        config = {};
      }

      if (_answerType == 'multipleChoice') {
        final mc = MultipleChoiceConfig.fromJson(config);
        _optionControllers = mc.options
            .map((o) => TextEditingController(text: o))
            .toList();
        while (_optionControllers.length < 2) {
          _optionControllers.add(TextEditingController());
        }
        _correctIndices = mc.correctIndices.toSet();
        _multipleCorrectEnabled = mc.multipleCorrect;
        _showCorrectCount = mc.showCorrectCount;
      } else {
        _optionControllers =
            List.generate(4, (_) => TextEditingController());
        _correctIndices = {0};
      }

      if (_answerType == 'typed') {
        final tc = TypedAnswerConfig.fromJson(config);
        _acceptedAnswerControllers = tc.acceptedAnswers
            .map((a) => TextEditingController(text: a))
            .toList();
      } else {
        _acceptedAnswerControllers = [TextEditingController()];
      }

      if (_answerType == 'imageClick') {
        final ic = ImageClickConfig.fromJson(config);
        _selectedImageAreas = ic.correctAreas;
      }

      if (_answerType == 'flashcard') {
        final fc = FlashcardConfig.fromJson(config);
        _flashcardFrontTextController =
            TextEditingController(text: fc.frontText ?? '');
        _flashcardBackTextController =
            TextEditingController(text: fc.backText ?? '');
        _flashcardFrontMedia.addAll(fc.frontMedia);
        _flashcardBackMedia.addAll(fc.backMedia);
        _flashcardRandomizeSides = fc.randomizeSides;
      } else {
        _flashcardFrontTextController = TextEditingController();
        _flashcardBackTextController = TextEditingController();
      }

      if (_answerType == 'sorting') {
        final sc = SortingConfig.fromJson(config);
        _sortingControllers = [
          for (var i = 0; i < sc.items.length; i++)
            TextEditingController(
                text: [sc.items[i], ...sc.alternatives[i]].join(', ')),
        ];
        while (_sortingControllers.length < 2) {
          _sortingControllers.add(TextEditingController());
        }
        _sortingShowPreFilled = sc.showPreFilled;
        _sortingManualAddItems = sc.manualAddItems;
      } else {
        _sortingControllers =
            List.generate(4, (_) => TextEditingController());
      }

      if (_answerType == 'set') {
        final sc = SetConfig.fromJson(config);
        _setControllers = [
          for (var i = 0; i < sc.answers.length; i++)
            TextEditingController(
                text: [sc.answers[i], ...sc.alternatives[i]].join(', ')),
        ];
        while (_setControllers.length < 2) {
          _setControllers.add(TextEditingController());
        }
      } else {
        _setControllers =
            List.generate(2, (_) => TextEditingController());
      }

      if (_answerType == 'external') {
        externalConfig = ExternalConfig.fromJson(config);
      }

      if (_answerType == 'mapRegion') {
        final mapConfig = MapRegionConfig.fromJson(config);
        _mapRegionId = mapConfig.regionId;
        _mapRegionLayer = mapConfig.layer;
      }
    } else {
      _optionControllers =
          List.generate(4, (_) => TextEditingController());
      _correctIndices = {0};
      _acceptedAnswerControllers = [TextEditingController()];
      _flashcardFrontTextController = TextEditingController();
      _flashcardBackTextController = TextEditingController();
      _sortingControllers =
          List.generate(4, (_) => TextEditingController());
      _setControllers =
          List.generate(2, (_) => TextEditingController());
    }
    _externalUrlController =
        TextEditingController(text: externalConfig?.url ?? '');
    _externalAppController =
        TextEditingController(text: externalConfig?.appInstructions ?? '');
    _externalItemCountController = TextEditingController(
        text: '${externalConfig?.itemCount ?? ExternalConfig().itemCount}');
    _externalAppPlatforms = {
      ...externalConfig?.appPlatforms ?? ExternalConfig.defaultAppPlatforms
    };

    // v2: {"v":2,"perImage":{...}}; v1: a bare OcclusionData.
    if (q?.occlusionConfig != null) {
      try {
        final occJson = jsonDecode(q!.occlusionConfig!) as Map<String, dynamic>;
        if (occJson.containsKey('perImage')) {
          final perImage = occJson['perImage'] as Map<String, dynamic>;
          _occlusionDataByImage = {
            for (final e in perImage.entries)
              e.key: OcclusionData.fromJson(e.value as Map<String, dynamic>)
          };
        } else {
          // v1 belongs to the first image.
          final legacy = OcclusionData.fromJson(occJson);
          if (!legacy.isEmpty) {
            if (_answerType == 'flashcard') {
              _occlusionDataByImage = {'front': legacy};
            } else if (_imagePathVariants.isNotEmpty) {
              _occlusionDataByImage = {_imagePathVariants.first: legacy};
            }
          }
        }
      } catch (_) {}
    }

    // imageClick has a single _imagePath instead.
    if (_answerType == 'imageClick' ||
        _answerType == 'flashcard' ||
        _answerType == 'mapRegion') {
      _imagePathVariants = [];
    } else if (q?.imagePathVariants != null) {
      try {
        _imagePathVariants =
            List<String>.from(jsonDecode(q!.imagePathVariants!));
      } catch (_) {
        _imagePathVariants = [];
      }
    } else if (q?.imagePath != null) {
      _imagePathVariants = [q!.imagePath!];
    } else {
      _imagePathVariants = [];
    }

    if (widget.isEditing) {
      _originalImagePaths = <String>{};
      for (final p in _imagePathVariants) {
        if (AppDatabase.isUserImagePath(p)) _originalImagePaths.add(p);
      }
      if (AppDatabase.isUserImagePath(_imagePath)) _originalImagePaths.add(_imagePath!);
      for (final p in [..._flashcardFrontMedia, ..._flashcardBackMedia]) {
        if (AppDatabase.isUserImagePath(p)) _originalImagePaths.add(p);
      }
    } else {
      _originalImagePaths = {};
    }

    _questionFocusNode = FocusNode();
    _explanationFocusNode = FocusNode()
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _optionFocusNodes = List.generate(_optionControllers.length, (_) => FocusNode());
    _acceptedAnswerFocusNodes = List.generate(_acceptedAnswerControllers.length, (_) => FocusNode());
    _sortingFocusNodes = List.generate(_sortingControllers.length, (_) => FocusNode());
    _setFocusNodes = List.generate(_setControllers.length, (_) => FocusNode());
    _flashcardBackFocusNode = FocusNode();
    // Tab moves to the back field; a multiline field would insert a tab.
    _flashcardFrontFocusNode = FocusNode(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.tab &&
            !HardwareKeyboard.instance.isShiftPressed) {
          _flashcardBackFocusNode.requestFocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_answerType == 'flashcard') {
        _flashcardFrontFocusNode.requestFocus();
      } else {
        _questionFocusNode.requestFocus();
      }
    });

    _addTextDirtyListener(_questionController);
    _addTextDirtyListener(_explanationController);
    for (final c in _optionControllers) { _addTextDirtyListener(c); }
    for (final c in _acceptedAnswerControllers) { _addTextDirtyListener(c); }
    _addTextDirtyListener(_flashcardFrontTextController);
    _addTextDirtyListener(_flashcardBackTextController);
    for (final c in _sortingControllers) { _addTextDirtyListener(c); }
    for (final c in _setControllers) { _addTextDirtyListener(c); }
    _addTextDirtyListener(_externalUrlController);
    _addTextDirtyListener(_externalAppController);
    _addTextDirtyListener(_externalItemCountController);
  }

  @override
  void dispose() {
    _questionController.dispose();
    _explanationController.dispose();
    for (final c in _optionControllers) { c.dispose(); }
    for (final c in _acceptedAnswerControllers) { c.dispose(); }
    _flashcardFrontTextController.dispose();
    _flashcardBackTextController.dispose();
    for (final c in _sortingControllers) { c.dispose(); }
    for (final c in _setControllers) { c.dispose(); }
    _externalUrlController.dispose();
    _externalAppController.dispose();
    _externalItemCountController.dispose();
    _questionFocusNode.dispose();
    _explanationFocusNode.dispose();
    for (final fn in _optionFocusNodes) { fn.dispose(); }
    for (final fn in _acceptedAnswerFocusNodes) { fn.dispose(); }
    for (final fn in _sortingFocusNodes) { fn.dispose(); }
    for (final fn in _setFocusNodes) { fn.dispose(); }
    _flashcardFrontFocusNode.dispose();
    _flashcardBackFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScreenShortcuts(
      onSave: _save,
      child: UnsavedChangesGuard(
      hasChanges: _hasChanges,
      message: l10n.unsavedChangesQuestion,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isEditing ? l10n.editQuestionAppBarTitle : l10n.addQuestionAppBarTitle),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  if (_answerType == 'mapRegion') ...[
                    const MapEditNotice(),
                    const SizedBox(height: 16),
                  ],
                  if (_answerType != 'flashcard') ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _questionController,
                            focusNode: _questionFocusNode,
                            onTap: collapseSelectionOnTap(_questionController),
                            decoration: InputDecoration(
                              labelText: l10n.questionLabel,
                              border: const OutlineInputBorder(),
                            ),
                            maxLines: null,
                            validator: (v) =>
                                v!.trim().isEmpty ? l10n.required : null,
                          ),
                        ),
                        // imageClick has its own image, an external quiz none.
                        if (_answerType != 'imageClick' &&
                            _answerType != 'external' &&
                            _answerType != 'mapRegion') ...[
                          const SizedBox(width: 4),
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Tooltip(
                              message: l10n.attachmentsRandomizedHint,
                              child: MediaAttachmentButton(
                                attachments: _imagePathVariants,
                                onAttach: _attachMediaVariant,
                                onRemove: _removeMediaVariant,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],

                  // A map question only works with its pack's map, so its type
                  // is fixed.
                  if (_answerType != 'mapRegion') ...[
                    AnswerTypeSelector(
                      selected: _answerType,
                      onChanged: _onAnswerTypeChanged,
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (_answerType == 'mapRegion')
                    MapRegionSection(
                      mapPath: _imagePath,
                      regionId: _mapRegionId,
                      layer: _mapRegionLayer,
                      onRegionChanged: (id) => setState(() {
                        _mapRegionId = id;
                        _isDirty = true;
                      }),
                    ),

                  if (_answerType == 'multipleChoice')
                    MultipleChoiceSection(
                      optionControllers: _optionControllers,
                      focusNodes: _optionFocusNodes,
                      correctIndices: _correctIndices,
                      multipleCorrectEnabled: _multipleCorrectEnabled,
                      showCorrectCount: _showCorrectCount,
                      onCorrectIndicesChanged: (v) => setState(() {
                        _correctIndices = v;
                        _isDirty = true;
                      }),
                      onMultipleCorrectChanged: (v) => setState(() {
                        _multipleCorrectEnabled = v;
                        if (!v && _correctIndices.length > 1) {
                          _correctIndices = {_correctIndices.first};
                        }
                        _isDirty = true;
                      }),
                      onShowCorrectCountChanged: (v) => setState(() {
                        _showCorrectCount = v;
                        _isDirty = true;
                      }),
                      onAddOption: () {
                        final c = TextEditingController();
                        final fn = FocusNode();
                        _addTextDirtyListener(c);
                        setState(() {
                          _optionControllers.add(c);
                          _optionFocusNodes.add(fn);
                        });
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) fn.requestFocus();
                        });
                      },
                      onRemoveOption: (i) => setState(() {
                        _optionControllers.removeAt(i).dispose();
                        _optionFocusNodes.removeAt(i).dispose();
                        _correctIndices = _correctIndices
                            .where((idx) => idx != i)
                            .map((idx) => idx > i ? idx - 1 : idx)
                            .toSet();
                        if (_correctIndices.isEmpty) _correctIndices = {0};
                        _isDirty = true;
                      }),
                    ),

                  if (_answerType == 'imageClick')
                    ImageClickSection(
                      pickerKey: _pickerKey,
                      imagePath: _imagePath,
                      selectedImageAreas: _selectedImageAreas,
                      onImageChanged: (path) {
                        final previous = _imagePath;
                        final isPending = _pickerKey.currentState?.hasPendingSource ?? false;
                        setState(() {
                          _imagePath = path;
                          _imageClickImagePending = path != null && isPending;
                          _selectedImageAreas = [];
                          _isDirty = true;
                        });
                        if (previous != path) _discardImage(previous);
                      },
                      onAreasChanged: (areas) => setState(() {
                        _selectedImageAreas = areas;
                        _isDirty = true;
                      }),
                    ),

                  if (_answerType == 'typed')
                    TypedAnswerSection(
                      controllers: _acceptedAnswerControllers,
                      focusNodes: _acceptedAnswerFocusNodes,
                      onAddVariant: () {
                        final c = TextEditingController();
                        final fn = FocusNode();
                        _addTextDirtyListener(c);
                        setState(() {
                          _acceptedAnswerControllers.add(c);
                          _acceptedAnswerFocusNodes.add(fn);
                        });
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) fn.requestFocus();
                        });
                      },
                      onRemoveVariant: (index) => setState(() {
                        _acceptedAnswerControllers.removeAt(index).dispose();
                        _acceptedAnswerFocusNodes.removeAt(index).dispose();
                        _isDirty = true;
                      }),
                    ),

                  if (_answerType == 'flashcard')
                    FlashcardSection(
                      onSwapSides: _swapFlashcardSides,
                      frontTextController: _flashcardFrontTextController,
                      backTextController: _flashcardBackTextController,
                      frontFocusNode: _flashcardFrontFocusNode,
                      backFocusNode: _flashcardBackFocusNode,
                      frontMedia: _flashcardFrontMedia,
                      backMedia: _flashcardBackMedia,
                      onAttachFront: (kind, path) =>
                          _attachFlashcardMedia(front: true, path: path),
                      onAttachBack: (kind, path) =>
                          _attachFlashcardMedia(front: false, path: path),
                      onRemoveFront: (path) =>
                          _removeFlashcardMedia(front: true, path: path),
                      onRemoveBack: (path) =>
                          _removeFlashcardMedia(front: false, path: path),
                    ),

                  if (_answerType == 'external')
                    ExternalSection(
                      urlController: _externalUrlController,
                      appController: _externalAppController,
                      itemCountController: _externalItemCountController,
                      appPlatforms: _externalAppPlatforms,
                      onAppPlatformsChanged: (v) => setState(() {
                        _externalAppPlatforms = v;
                        _isDirty = true;
                      }),
                      questionId: widget.question?.id,
                    ),

                  if (_answerType == 'set')
                    SetSection(
                      answerControllers: _setControllers,
                      focusNodes: _setFocusNodes,
                      onAddAnswer: () {
                        final c = TextEditingController();
                        final fn = FocusNode();
                        _addTextDirtyListener(c);
                        setState(() {
                          _setControllers.add(c);
                          _setFocusNodes.add(fn);
                        });
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) fn.requestFocus();
                        });
                      },
                      onRemoveAnswer: (i) => setState(() {
                        _setControllers.removeAt(i).dispose();
                        _setFocusNodes.removeAt(i).dispose();
                        _isDirty = true;
                      }),
                    ),

                  if (_answerType == 'sorting')
                    SortingSection(
                      itemControllers: _sortingControllers,
                      focusNodes: _sortingFocusNodes,
                      showPreFilled: _sortingShowPreFilled,
                      onShowPreFilledChanged: (v) => setState(() {
                        _sortingShowPreFilled = v;
                        _isDirty = true;
                      }),
                      manualAddItems: _sortingManualAddItems,
                      onManualAddItemsChanged: (v) => setState(() {
                        _sortingManualAddItems = v;
                        _isDirty = true;
                      }),
                      onAddItem: () {
                        final c = TextEditingController();
                        final fn = FocusNode();
                        _addTextDirtyListener(c);
                        setState(() {
                          _sortingControllers.add(c);
                          _sortingFocusNodes.add(fn);
                        });
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) fn.requestFocus();
                        });
                      },
                      onRemoveItem: (i) => setState(() {
                        _sortingControllers.removeAt(i).dispose();
                        _sortingFocusNodes.removeAt(i).dispose();
                        _isDirty = true;
                      }),
                    ),

                  if (_occlusionImages.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    OcclusionSection(
                      images: _occlusionImages,
                      occlusionDataByImage: _occlusionDataByImage,
                      firstVariantOnlyWarning:
                          _flashcardOcclusionSkipsVariants,
                      onChanged: (map) => setState(() {
                        _occlusionDataByImage = map;
                        _isDirty = true;
                      }),
                    ),
                    const SizedBox(height: 8),
                  ],

                  const Divider(),
                  const SizedBox(height: 8),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 150),
                    alignment: Alignment.topCenter,
                    child: TextFormField(
                      controller: _explanationController,
                      focusNode: _explanationFocusNode,
                      onTap: collapseSelectionOnTap(_explanationController),
                      keyboardType: TextInputType.multiline,
                      minLines: _explanationFocusNode.hasFocus ? 8 : 1,
                      maxLines: _explanationFocusNode.hasFocus ? null : 1,
                      decoration: InputDecoration(
                        labelText: l10n.explanationOptional,
                        helperText: l10n.explanationMarkdownHint,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: Text(widget.isEditing ? l10n.saveChanges : l10n.saveQuestion),
                  ),
                  if (_answerType == 'flashcard') ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _saveAndAddReversed,
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(l10n.flashcardSaveAndAddReversed),
                    ),
                  ],
                ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }

  void _swapFlashcardSides() {
    setState(() {
      final frontText = _flashcardFrontTextController.text;
      _flashcardFrontTextController.text = _flashcardBackTextController.text;
      _flashcardBackTextController.text = frontText;

      final frontMedia = List.of(_flashcardFrontMedia);
      _flashcardFrontMedia
        ..clear()
        ..addAll(_flashcardBackMedia);
      _flashcardBackMedia
        ..clear()
        ..addAll(frontMedia);

      final occlusion = Map.of(_occlusionDataByImage);
      final front = occlusion.remove('front');
      final back = occlusion.remove('back');
      if (back != null) occlusion['front'] = back;
      if (front != null) occlusion['back'] = front;
      _occlusionDataByImage = occlusion;

      _isDirty = true;
    });
  }

  // ── Attachment handling ────────────────────────────────────────────────────

  /// The file is copied into storage on save, not here (tracked in
  /// [_pendingVariantSources]).
  Future<void> _attachMediaVariant(MediaKind kind, String path) async {
    if (!mounted) return;
    setState(() {
      _imagePathVariants.add(path);
      // A library pick is a stored filename, any other pick an absolute path.
      if (!isStoredMedia(path)) _pendingVariantSources.add(path);
      _isDirty = true;
    });
  }

  /// Appends an attachment. The button offers only the kind already attached.
  Future<void> _attachFlashcardMedia(
      {required bool front, required String path}) async {
    final media = front ? _flashcardFrontMedia : _flashcardBackMedia;
    if (media.contains(path) || !mounted) return;
    setState(() {
      media.add(path);
      // A library pick is a stored filename, any other pick an absolute path.
      if (!isStoredMedia(path)) _flashcardPendingSources.add(path);
      _isDirty = true;
    });
  }

  /// The occlusion belongs to the first attachment and goes with it.
  void _removeFlashcardMedia({required bool front, required String path}) {
    final media = front ? _flashcardFrontMedia : _flashcardBackMedia;
    final index = media.indexOf(path);
    if (index < 0) return;
    setState(() {
      if (index == 0) _occlusionDataByImage.remove(front ? 'front' : 'back');
      media.removeAt(index);
      if (!_flashcardFrontMedia.contains(path) &&
          !_flashcardBackMedia.contains(path)) {
        _flashcardPendingSources.remove(path);
      }
      _isDirty = true;
    });
    _discardImage(path);
  }

  /// Copies pending picks into storage and returns the final list.
  Future<List<String>> _flushFlashcardMedia(List<String> media) async {
    for (var i = 0; i < media.length; i++) {
      final path = media[i];
      if (!_flashcardPendingSources.contains(path)) continue;
      // ?? keeps the source, so a failed copy does not strip the attachment.
      final stored = await copyMediaIntoStorage(path) ?? path;
      media[i] = stored;
      if (stored != path) _flashcardPendingSources.remove(path);
    }
    if (mounted) setState(() {});
    return List.of(media);
  }

  void _removeMediaVariant(String path) {
    setState(() {
      _imagePathVariants.remove(path);
      _occlusionDataByImage.remove(path);
      // A pending source was never copied, so there is no file to delete.
      _pendingVariantSources.remove(path);
      _isDirty = true;
    });
    _discardImage(path);
  }

  /// Every image path still in use by the form.
  // No `?x` elements: build_runner's bundled analyzer cannot parse them.
  Set<String> get _pathsStillInForm => {
        // ignore: use_null_aware_elements
        if (_imagePath != null) _imagePath!,
        ..._flashcardFrontMedia,
        ..._flashcardBackMedia,
        ..._imagePathVariants,
      };

  /// Called when [path] is removed from a slot or replaced. Forgets the cached
  /// decode, and deletes the file only when it:
  /// - is in app storage (a pending pick is still the user's own file);
  /// - was added since the screen opened (the save-time prompt handles older
  /// ones, so discarding the edit loses nothing);
  /// - is used nowhere else in this form or in the library.
  Future<void> _discardImage(String? path) async {
    if (path == null || path.isEmpty) return;
    await evictImageCache(path);
    if (!AppDatabase.isUserImagePath(path)) return;
    if (!isStoredMedia(path)) return;
    if (_originalImagePaths.contains(path)) return;
    if (_pathsStillInForm.contains(path)) return;
    final referenced = await widget.db.getAllReferencedUserImagePaths();
    if (referenced.contains(path)) return;
    await deleteAppImageFile(path);
  }

  Future<void> _showOrphanPromptAndDelete(Set<String> removedPaths) async {
    if (!widget.isEditing || removedPaths.isEmpty) return;
    final userPaths = removedPaths.where(AppDatabase.isUserImagePath).toSet();
    if (userPaths.isEmpty) return;
    final allReferenced = await widget.db.getAllReferencedUserImagePaths();
    final orphaned = userPaths.difference(allReferenced).toList();
    if (orphaned.isEmpty || !mounted) return;
    final l10n = AppLocalizations.of(context);
    bool deleteOrphans = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDlg) => AlertDialog(
          title: Text(l10n.saveOrphanImagesTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.saveOrphanImagesContent),
              const SizedBox(height: 12),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  l10n.deleteOrphanImages(orphaned.length),
                  style: const TextStyle(fontSize: 13),
                ),
                value: deleteOrphans,
                onChanged: (v) => setStateDlg(() => deleteOrphans = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.delete),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && deleteOrphans) {
      for (final path in orphaned) {
        await deleteAppImageFile(path);
      }
    }
  }

  // ── Answer type switching ──────────────────────────────────────────────────

  /// Occlusion keys that cannot be remapped to [newType] and will be lost.
  Set<String> _computeLostOcclusionKeys(String newType) {
    if (_occlusionDataByImage.isEmpty) return {};
    final nonEmptyKeys = _occlusionDataByImage.entries
        .where((e) => !e.value.isEmpty)
        .map((e) => e.key)
        .toSet();
    if (nonEmptyKeys.isEmpty) return {};

    if (newType == 'imageClick') return nonEmptyKeys;

    final oldIsVariant = _answerType != 'flashcard' && _answerType != 'imageClick';
    final newIsVariant = newType != 'flashcard' && newType != 'imageClick';

    if (oldIsVariant && newIsVariant) return {};

    if (_answerType == 'imageClick') return {};

    // 'front' moves to carryImage, 'back' is lost.
    if (_answerType == 'flashcard' && newIsVariant) {
      final canRemap = _flashcardFrontImagePath != null && nonEmptyKeys.contains('front');
      final lost = <String>{};
      if (nonEmptyKeys.contains('back')) lost.add('back');
      if (!canRemap && nonEmptyKeys.contains('front')) lost.add('front');
      return lost;
    }

    // The first variant becomes 'front', the others are lost.
    if (oldIsVariant && newType == 'flashcard') {
      final carryImage = _imagePathVariants.isNotEmpty ? _imagePathVariants.first : null;
      return nonEmptyKeys.where((k) => k != carryImage).toSet();
    }

    return {};
  }

  Map<String, OcclusionData> _remapOcclusionForTypeSwitch(
      String newType, String? carryImage) {
    if (_occlusionDataByImage.isEmpty) return {};
    if (newType == 'imageClick') return {};

    final oldIsVariant = _answerType != 'flashcard' && _answerType != 'imageClick';
    final newIsVariant = newType != 'flashcard' && newType != 'imageClick';

    if (oldIsVariant && newIsVariant) return Map.from(_occlusionDataByImage);
    if (_answerType == 'imageClick') return {};

    if (_answerType == 'flashcard' && newIsVariant && carryImage != null) {
      final frontData = _occlusionDataByImage['front'];
      if (frontData != null && !frontData.isEmpty) return {carryImage: frontData};
      return {};
    }

    if (oldIsVariant && newType == 'flashcard' && carryImage != null) {
      final carryData = _occlusionDataByImage[carryImage];
      if (carryData != null && !carryData.isEmpty) return {'front': carryData};
      return {};
    }

    return {};
  }

  /// Copies the non-empty rows of [from] in order, resizing the target to at
  /// least two rows. Does nothing when [from] is empty, so existing rows are
  /// never wiped.
  void _copyRows(List<TextEditingController> from,
      List<TextEditingController> toControllers, List<FocusNode> toFocusNodes) {
    final texts = [
      for (final c in from)
        if (c.text.trim().isNotEmpty) c.text,
    ];
    if (texts.isEmpty) return;
    final targetLength = texts.length < 2 ? 2 : texts.length;
    while (toControllers.length < targetLength) {
      final c = TextEditingController();
      _addTextDirtyListener(c);
      toControllers.add(c);
      toFocusNodes.add(FocusNode());
    }
    while (toControllers.length > targetLength) {
      toControllers.removeLast().dispose();
      toFocusNodes.removeLast().dispose();
    }
    for (var i = 0; i < targetLength; i++) {
      toControllers[i].text = i < texts.length ? texts[i] : '';
    }
  }

  Future<void> _onAnswerTypeChanged(String newType) async {
    if (newType == _answerType) return;

    final lostKeys = _computeLostOcclusionKeys(newType);
    if (lostKeys.isNotEmpty && mounted) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.occlusionTypeChangeTitle),
          content: Text(l10n.occlusionTypeChangeContent(lostKeys.length)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.occlusionTypeChangeContinue),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    // Carried even when pending.
    String? carryImage;
    bool carryIsPending = false;
    if (_answerType == 'flashcard') {
      carryImage = _flashcardFrontImagePath;
      carryIsPending = _flashcardPendingSources.contains(carryImage);
    } else if (_answerType == 'imageClick') {
      carryImage = _imagePath;
      carryIsPending = _imageClickImagePending;
    } else if (_imagePathVariants.isNotEmpty) {
      carryImage = _imagePathVariants.first;
      carryIsPending = _pendingVariantSources.contains(carryImage);
    }

    // Everything but carryImage is dropped, as with the X button.
    final droppedPaths = _pathsStillInForm
        // ignore: use_null_aware_elements
        .difference({if (carryImage != null) carryImage});

    final newOcclusion = _remapOcclusionForTypeSwitch(newType, carryImage);

    // The question field maps to the front, a typed question's first accepted
    // answer to the back.
    if (newType == 'flashcard' && _answerType != 'flashcard') {
      _flashcardFrontTextController.text = _questionController.text;
      if (_answerType == 'typed' && _acceptedAnswerControllers.isNotEmpty) {
        _flashcardBackTextController.text = _acceptedAnswerControllers.first.text;
      }
    } else if (_answerType == 'flashcard' && newType != 'flashcard') {
      _questionController.text = _flashcardFrontTextController.text;
      if (newType == 'typed' && _acceptedAnswerControllers.isNotEmpty) {
        _acceptedAnswerControllers.first.text = _flashcardBackTextController.text;
      }
    }

    // Set and sorting share the same row format.
    if (_answerType == 'set' && newType == 'sorting') {
      _copyRows(_setControllers, _sortingControllers, _sortingFocusNodes);
    } else if (_answerType == 'sorting' && newType == 'set') {
      _copyRows(_sortingControllers, _setControllers, _setFocusNodes);
    }

    setState(() {
      if (_answerType == 'flashcard') {
        _flashcardFrontMedia.clear();
        _flashcardBackMedia.clear();
        _flashcardPendingSources.clear();
      } else if (_answerType == 'imageClick') {
        _imagePath = null;
        _imageClickImagePending = false;
        _selectedImageAreas = [];
      } else {
        _imagePathVariants.clear();
        _pendingVariantSources.clear();
      }

      if (carryImage != null) {
        if (newType == 'flashcard') {
          _flashcardFrontMedia.add(carryImage);
          if (carryIsPending) _flashcardPendingSources.add(carryImage);
        } else if (newType == 'imageClick') {
          _imagePath = carryImage;
          _imageClickImagePending = carryIsPending;
        } else {
          _imagePathVariants.add(carryImage);
          if (carryIsPending) _pendingVariantSources.add(carryImage);
        }
      }

      _occlusionDataByImage = newOcclusion;
      _answerType = newType;
      _isDirty = true;
    });

    for (final path in droppedPaths) {
      await _discardImage(path);
    }
  }

  /// Blocks a second save, which would insert the question again.
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    try {
      await _persist();
    } finally {
      _saving = false;
    }
  }

  Future<void> _persist() async {
    if (!_formKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context);
    var questionText = _questionController.text.trim();

    final String answerConfig;
    String? singleImagePath; // only set for imageClick / flashcard
    var resolvedFrontMedia = const <String>[];
    var resolvedBackMedia = const <String>[];

    if (_answerType == 'multipleChoice') {
      if (_correctIndices.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.selectAtLeastOneCorrect)));
        return;
      }
      answerConfig = jsonEncode({
        'options': _optionControllers.map((c) => c.text.trim()).toList(),
        'correctIndices': _correctIndices.toList(),
        'scrambleOptions': true,
        if (_multipleCorrectEnabled) 'multipleCorrect': true,
        if (_showCorrectCount) 'showCorrectCount': true,
      });
    } else if (_answerType == 'imageClick') {
      if (_imageClickImagePending && _imagePath != null) {
        // ?? keeps the old value, so a failed copy does not strip the
        // attachment.
        singleImagePath = await copyMediaIntoStorage(_imagePath!) ?? _imagePath;
        if (mounted) setState(() { _imagePath = singleImagePath; _imageClickImagePending = false; });
      } else {
        singleImagePath = await _pickerKey.currentState
            ?.applyAutoName('question_$questionText') ?? _imagePath;
      }
      if (!mounted) return;
      if (_selectedImageAreas.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.pleaseDefineClickArea)));
        return;
      }
      answerConfig = jsonEncode(
          ImageClickConfig(correctAreas: _selectedImageAreas).toJson());
    } else if (_answerType == 'flashcard') {
      final frontText = _flashcardFrontTextController.text.trim();
      final backText = _flashcardBackTextController.text.trim();
      // List views show questionText, so it is filled from the card.
      questionText = frontText.isNotEmpty ? frontText : backText.isNotEmpty ? backText : 'Flashcard';
      resolvedFrontMedia = await _flushFlashcardMedia(_flashcardFrontMedia);
      resolvedBackMedia = await _flushFlashcardMedia(_flashcardBackMedia);
      if (!mounted) return;

      if (frontText.isEmpty && resolvedFrontMedia.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.flashcardFrontRequired)));
        return;
      }
      if (backText.isEmpty && resolvedBackMedia.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.flashcardBackRequired)));
        return;
      }

      answerConfig = jsonEncode(FlashcardConfig.withMedia(
        frontText: frontText.isEmpty ? null : frontText,
        frontMedia: resolvedFrontMedia,
        backText: backText.isEmpty ? null : backText,
        backMedia: resolvedBackMedia,
        randomizeSides: _flashcardRandomizeSides,
      ).toJson());
    } else if (_answerType == 'sorting') {
      // Comma-separated: canonical item first, then alternatives.
      final items = <String>[];
      final alternatives = <List<String>>[];
      for (final c in _sortingControllers) {
        final forms = <String>[];
        final seen = <String>{};
        for (final part in c.text.split(',')) {
          final trimmed = part.trim();
          if (trimmed.isEmpty) continue;
          if (seen.add(trimmed.toLowerCase())) forms.add(trimmed);
        }
        if (forms.isEmpty) continue;
        items.add(forms.first);
        alternatives.add(forms.sublist(1));
      }
      if (items.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.sortingAtLeastTwo)),
        );
        return;
      }
      answerConfig = jsonEncode(SortingConfig(
        items: items,
        alternatives: alternatives,
        showPreFilled: _sortingShowPreFilled,
        manualAddItems: _sortingManualAddItems,
      ).toJson());
    } else if (_answerType == 'set') {
      // Comma-separated: canonical answer first, then alternatives.
      final answers = <String>[];
      final alternatives = <List<String>>[];
      for (final c in _setControllers) {
        final forms = <String>[];
        final seen = <String>{};
        for (final part in c.text.split(',')) {
          final trimmed = part.trim();
          if (trimmed.isEmpty) continue;
          if (seen.add(trimmed.toLowerCase())) forms.add(trimmed);
        }
        if (forms.isEmpty) continue;
        answers.add(forms.first);
        alternatives.add(forms.sublist(1));
      }
      if (answers.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.setAtLeastTwo)),
        );
        return;
      }
      answerConfig = jsonEncode(
          SetConfig(answers: answers, alternatives: alternatives).toJson());
    } else if (_answerType == 'external') {
      void fail(String message) => ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      final url = _externalUrlController.text.trim();
      final app = _externalAppController.text.trim();
      final itemCount = int.tryParse(_externalItemCountController.text.trim());
      if (url.isEmpty && app.isEmpty) {
        fail(l10n.externalNeedsSource);
        return;
      }
      final uri = Uri.tryParse(url);
      if (url.isNotEmpty &&
          (uri == null ||
              !(uri.scheme == 'http' || uri.scheme == 'https') ||
              uri.host.isEmpty)) {
        fail(l10n.externalInvalidUrl);
        return;
      }
      if (app.isNotEmpty && _externalAppPlatforms.isEmpty) {
        fail(l10n.externalNeedsPlatform);
        return;
      }
      if (itemCount == null || itemCount < 1) {
        fail(l10n.externalItemCountInvalid);
        return;
      }
      answerConfig = jsonEncode(ExternalConfig(
        url: url.isEmpty ? null : url,
        appInstructions: app.isEmpty ? null : app,
        appPlatforms: _externalAppPlatforms,
        itemCount: itemCount,
      ).toJson());
    } else if (_answerType == 'mapRegion') {
      singleImagePath = _imagePath;
      answerConfig =
          jsonEncode(MapRegionConfig(regionId: _mapRegionId, layer: _mapRegionLayer)
              .toJson());
    } else {
      answerConfig = jsonEncode({
        'acceptedAnswers': _acceptedAnswerControllers
            .map((c) => c.text.trim())
            .where((s) => s.isNotEmpty)
            .toList(),
      });
    }

    if (_pendingVariantSources.isNotEmpty) {
      final oldPaths = List<String>.from(_imagePathVariants);
      final resolved = <String>[];
      for (final path in _imagePathVariants) {
        if (_pendingVariantSources.contains(path)) {
          resolved.add(await copyMediaIntoStorage(path) ?? path);
        } else {
          resolved.add(path);
        }
      }
      _imagePathVariants
        ..clear()
        ..addAll(resolved);
      _pendingVariantSources.clear();
      // Occlusion is keyed by path, which changes when a file is copied.
      final remapped = <String, OcclusionData>{};
      for (int i = 0; i < oldPaths.length; i++) {
        final entry = _occlusionDataByImage[oldPaths[i]];
        if (entry != null) remapped[_imagePathVariants[i]] = entry;
      }
      for (final e in _occlusionDataByImage.entries) {
        if (!oldPaths.contains(e.key)) remapped[e.key] = e.value;
      }
      _occlusionDataByImage = remapped;
    }

    // imageClick and flashcard have no variants; for other types the list fills
    // both columns.
    final bool usesVariants = _answerType != 'imageClick' &&
        _answerType != 'flashcard' &&
        _answerType != 'mapRegion';
    final String? finalImagePath = usesVariants
        ? (_imagePathVariants.isEmpty ? null : _imagePathVariants.first)
        : singleImagePath;
    final String? finalVariantsJson = usesVariants && _imagePathVariants.isNotEmpty
        ? jsonEncode(_imagePathVariants)
        : null;

    final explanation = _explanationController.text.trim();
    final nonEmptyOcclusion = Map.fromEntries(
      _occlusionDataByImage.entries.where((e) => !e.value.isEmpty),
    );
    final String? occlusionConfigJson = nonEmptyOcclusion.isNotEmpty
        ? jsonEncode({
            'v': 2,
            'perImage': {
              for (final e in nonEmptyOcclusion.entries) e.key: e.value.toJson(),
            },
          })
        : null;

    final companion = QuestionsCompanion(
      questionText: Value(questionText),
      answerType: Value(_answerType),
      answerConfig: Value(answerConfig),
      explanation: Value(explanation.isEmpty ? null : explanation),
      imagePath: Value(finalImagePath),
      imagePathVariants: Value(finalVariantsJson),
      occlusionConfig: Value(occlusionConfigJson),
      updatedAt: Value(DateTime.now()),
    );

    final String questionId;
    if (widget.isEditing) {
      await (widget.db.update(widget.db.questions)
        ..where((t) => t.id.equals(widget.question!.id)))
          .write(companion);
      questionId = widget.question!.id;
    } else {
      questionId = await widget.db.insertQuestionIntoQuiz(
        quizId: widget.quizId,
        question: companion,
      );
    }

    await QuestionService().refresh();

    if (!widget.isEditing) {
      await SrsService().enrollIfQuizEnabled(widget.quizId, questionId);
    }

    if (widget.isEditing && mounted) {
      final finalUserPaths = <String>{
        if (AppDatabase.isUserImagePath(finalImagePath)) finalImagePath!,
        for (final p in _imagePathVariants)
          if (AppDatabase.isUserImagePath(p)) p,
        for (final p in [...resolvedFrontMedia, ...resolvedBackMedia])
          if (AppDatabase.isUserImagePath(p)) p,
        if (AppDatabase.isUserImagePath(singleImagePath)) singleImagePath!,
      };
      await _showOrphanPromptAndDelete(_originalImagePaths.difference(finalUserPaths));
    }

    if (mounted) Navigator.pop(context, {'id': questionId, 'isNew': !widget.isEditing});
  }

  Future<void> _saveAndAddReversed() async {
    if (!_formKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context);

    final frontText = _flashcardFrontTextController.text.trim();
    final backText = _flashcardBackTextController.text.trim();
    final questionText = frontText.isNotEmpty ? frontText : backText.isNotEmpty ? backText : 'Flashcard';

    final frontMedia = await _flushFlashcardMedia(_flashcardFrontMedia);
    final backMedia = await _flushFlashcardMedia(_flashcardBackMedia);
    if (!mounted) return;

    if (frontText.isEmpty && frontMedia.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.flashcardFrontRequired)));
      return;
    }
    if (backText.isEmpty && backMedia.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.flashcardBackRequired)));
      return;
    }

    final explanation = _explanationController.text.trim();
    final nonEmptyOcclusionR = Map.fromEntries(
      _occlusionDataByImage.entries.where((e) => !e.value.isEmpty),
    );
    final occlusionConfigJson = nonEmptyOcclusionR.isNotEmpty
        ? jsonEncode({
            'v': 2,
            'perImage': {
              for (final e in nonEmptyOcclusionR.entries) e.key: e.value.toJson(),
            },
          })
        : null;

    final mainConfig = jsonEncode(FlashcardConfig.withMedia(
      frontText: frontText.isEmpty ? null : frontText,
      frontMedia: frontMedia,
      backText: backText.isEmpty ? null : backText,
      backMedia: backMedia,
      randomizeSides: _flashcardRandomizeSides,
    ).toJson());

    final mainCompanion = QuestionsCompanion(
      questionText: Value(questionText),
      answerType: const Value('flashcard'),
      answerConfig: Value(mainConfig),
      explanation: Value(explanation.isEmpty ? null : explanation),
      occlusionConfig: Value(occlusionConfigJson),
      updatedAt: Value(DateTime.now()),
    );

    String? mainId;
    if (widget.isEditing) {
      await (widget.db.update(widget.db.questions)
        ..where((t) => t.id.equals(widget.question!.id)))
          .write(mainCompanion);
    } else {
      mainId = await widget.db.insertQuestionIntoQuiz(
        quizId: widget.quizId,
        question: mainCompanion,
      );
    }

    final reversedQuestionText = backText.isNotEmpty ? backText : frontText.isNotEmpty ? frontText : 'Flashcard';
    final reversedConfig = jsonEncode(FlashcardConfig.withMedia(
      frontText: backText.isEmpty ? null : backText,
      frontMedia: backMedia,
      backText: frontText.isEmpty ? null : frontText,
      backMedia: frontMedia,
      randomizeSides: _flashcardRandomizeSides,
    ).toJson());

    final reversedId = await widget.db.insertQuestionIntoQuiz(
      quizId: widget.quizId,
      question: QuestionsCompanion(
        questionText: Value(reversedQuestionText),
        answerType: const Value('flashcard'),
        answerConfig: Value(reversedConfig),
        explanation: Value(explanation.isEmpty ? null : explanation),
      ),
    );

    await QuestionService().refresh();

    if (mainId != null) {
      await SrsService().enrollIfQuizEnabled(widget.quizId, mainId);
    }
    await SrsService().enrollIfQuizEnabled(widget.quizId, reversedId);

    if (widget.isEditing && mounted) {
      final finalUserPaths = <String>{
        for (final p in [...frontMedia, ...backMedia])
          if (AppDatabase.isUserImagePath(p)) p,
      };
      await _showOrphanPromptAndDelete(_originalImagePaths.difference(finalUserPaths));
    }

    if (mounted) Navigator.pop(context, {'id': reversedId, 'isNew': true});
  }
}
