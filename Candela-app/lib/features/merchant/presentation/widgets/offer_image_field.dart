import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class OfferImageField extends StatefulWidget {
  const OfferImageField({
    super.key,
    required this.onChanged,
    this.existingUrl,
    this.enabled = true,
  });

  final ValueChanged<XFile?> onChanged;
  final String? existingUrl;
  final bool enabled;

  @override
  State<OfferImageField> createState() => _OfferImageFieldState();
}

class _OfferImageFieldState extends State<OfferImageField> {
  Uint8List? _preview;
  String? _error;
  bool _picking = false;

  Future<void> _pickImage() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image == null || !mounted) return;
      if (!RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(image.name) ||
          await image.length() > 5 * 1024 * 1024) {
        if (mounted) {
          setState(() => _error = 'اختر صورة JPG أو PNG أو WebP بحجم لا يتجاوز 5 ميغابايت.');
        }
        return;
      }
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() => _preview = bytes);
      widget.onChanged(image);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذر فتح الصورة. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final existingUrl = widget.existingUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (preview != null || (existingUrl != null && existingUrl.isNotEmpty))
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 144,
              width: double.infinity,
              child: preview != null
                  ? Image.memory(preview, fit: BoxFit.cover)
                  : Image.network(
                      existingUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined),
                    ),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: widget.enabled && !_picking ? _pickImage : null,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(preview != null || existingUrl?.isNotEmpty == true
                  ? 'تغيير صورة العرض'
                  : 'إضافة صورة للعرض'),
            ),
            if (preview != null)
              TextButton(
                onPressed: widget.enabled && !_picking
                    ? () {
                        setState(() {
                          _preview = null;
                          _error = null;
                        });
                        widget.onChanged(null);
                      }
                    : null,
                child: const Text('إزالة الصورة المختارة'),
              ),
          ],
        ),
        if (_error != null)
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
    );
  }
}
