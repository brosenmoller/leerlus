import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:leerlus/utils/image_storage.dart';
import 'app_image.dart';
import 'image_browser_dialog.dart';
import 'package:leerlus/l10n/app_localizations.dart';

class ImagePickerField extends StatefulWidget {
  final String? initialPath;
  final ValueChanged<String?> onChanged;
  final String label;

  const ImagePickerField({
    super.key,
    this.initialPath,
    required this.onChanged,
    this.label = 'Image',
  });

  @override
  State<ImagePickerField> createState() => ImagePickerFieldState();
}

class ImagePickerFieldState extends State<ImagePickerField> {
  String? _currentPath;
  String? _pendingSourcePath;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.initialPath;
  }

  /// Whether a picked file is not yet copied into storage.
  bool get hasPendingSource => _pendingSourcePath != null;

  /// Call on save. Copies a pending pick into storage and returns the final
  /// path.
  Future<String?> applyAutoName(String suggestedName) async {
    if (_pendingSourcePath != null) {
      final saved = await copyImageIntoStorage(_pendingSourcePath!);
      if (mounted) {
        setState(() {
          _currentPath = saved;
          _pendingSourcePath = null;
        });
      }
      return saved;
    }
    return _currentPath;
  }

  Future<void> _pickFromExisting() async {
    final picked = await ImageBrowserDialog.show(context);
    if (picked == null) return;
    await evictImageCache(picked);
    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      setState(() => _currentPath = picked);
      widget.onChanged(picked);
    }
  }

  Future<void> _pickFromExplorer() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result?.files.single.path == null) return;
    final sourcePath = result!.files.single.path!;
    // The cache is keyed on the path alone, and the file may have changed.
    await evictImageCache(sourcePath);
    await Future.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      setState(() {
        _currentPath = sourcePath;
        _pendingSourcePath = sourcePath;
      });
      widget.onChanged(sourcePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (_currentPath != null) ...[
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: AppImage(path: _currentPath, fit: BoxFit.cover, width: 100),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _currentPath = null;
                      _pendingSourcePath = null;
                    });
                    widget.onChanged(null);
                  },
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickFromExplorer,
                icon: const Icon(Icons.file_open_outlined, size: 16),
                label: Text(AppLocalizations.of(context).imagePickerNew),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickFromExisting,
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: Text(AppLocalizations.of(context).imagePickerExisting),
                style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
