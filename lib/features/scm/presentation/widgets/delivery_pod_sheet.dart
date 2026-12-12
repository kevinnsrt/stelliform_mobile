import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:stelliform_mobile/app/config/app_colors.dart';
import 'package:stelliform_mobile/core/widgets/app_surface_card.dart';
import 'package:stelliform_mobile/core/widgets/custom_button.dart';
import 'package:stelliform_mobile/core/widgets/custom_textfield.dart';
import 'package:stelliform_mobile/core/widgets/loading_indicator.dart';
import 'package:stelliform_mobile/features/scm/controllers/scm_controller.dart';
import 'package:stelliform_mobile/features/scm/data/scm_models.dart';

/// Executive Proof of Delivery (POD) capture bottom sheet with rounded photo
/// & digital signature frames.
class DeliveryPodSheet extends StatefulWidget {
  const DeliveryPodSheet({required this.order, super.key});

  final DeliveryOrder order;

  static Future<bool?> show(BuildContext context, DeliveryOrder order) {
    final palette = AppColors.of(context);
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DeliveryPodSheet(order: order),
    );
  }

  @override
  State<DeliveryPodSheet> createState() => _DeliveryPodSheetState();
}

class _DeliveryPodSheetState extends State<DeliveryPodSheet> {
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _receiverNameController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  final List<List<Offset>> _signatureStrokes = [];
  List<Offset> _activeStroke = [];
  Size _canvasSize = const Size(320, 160);

  Uint8List? _proofPhotoBytes;
  String? _proofPhotoName;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _receiverNameController.text = widget.order.receiverName ?? '';
    _notesController.text = widget.order.notes ?? '';
    _proofPhotoBytes = widget.order.proofPhotoBytes;
    _proofPhotoName = widget.order.proofPhotoName;
  }

  @override
  void dispose() {
    _receiverNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickProofPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _proofPhotoBytes = bytes;
        _proofPhotoName = picked.name;
      });
    } on MissingPluginException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kamera/Galeri tidak tersedia pada platform ini.'),
        ),
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message ?? 'Gagal mengakses kamera/galeri.'),
        ),
      );
    }
  }

  Future<Uint8List?> _exportSignaturePng() async {
    if (_signatureStrokes.isEmpty) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final width = _canvasSize.width > 0 ? _canvasSize.width : 320.0;
    final height = _canvasSize.height > 0 ? _canvasSize.height : 160.0;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    );

    final strokePaint = Paint()
      ..color = AppColors.lightTextPrimary
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in _signatureStrokes) {
      if (stroke.length < 2) {
        if (stroke.isNotEmpty) {
          canvas.drawCircle(stroke.first, 1.6, strokePaint);
        }
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, strokePaint);
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.round(), height.round());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final signaturePng = await _exportSignaturePng();
    if (!mounted) return;
    if (_proofPhotoBytes == null || _proofPhotoBytes!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lampirkan foto bukti serah terima barang.'),
        ),
      );
      return;
    }
    if (signaturePng == null || signaturePng.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tanda tangan digital penerima wajib diisi.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final scm = context.read<ScmController>();
    final success = await scm.submitProofOfDelivery(
      orderId: widget.order.id,
      receiverName: _receiverNameController.text,
      proofPhotoBytes: _proofPhotoBytes,
      proofPhotoName: _proofPhotoName,
      signatureBytes: signaturePng,
      notes: _notesController.text,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (!success) {
      ApiErrorFeedback.showSnackBar(
        context,
        scm.lastException ?? scm.errorMessage,
        fallbackMessage: 'Lengkapi foto bukti & tanda tangan pelanggan.',
      );
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SizedBox(
        height: maxHeight,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Upload Bukti Pengiriman',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.order.suratJalanNumber} • ${widget.order.customerName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSurfaceCard(
                      backgroundColor: palette.surfaceMuted,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Foto Bukti Serah Terima',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ambil foto material yang telah diturunkan di lokasi pelanggan.',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_proofPhotoBytes != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Stack(
                                alignment: Alignment.topRight,
                                children: [
                                  Image.memory(
                                    _proofPhotoBytes!,
                                    height: 172,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: IconButton.filled(
                                      tooltip: 'Hapus foto bukti',
                                      style: IconButton.styleFrom(
                                        backgroundColor: palette.danger,
                                        foregroundColor: palette.onDanger,
                                      ),
                                      icon: Icon(
                                        Icons.delete_rounded,
                                        size: 18,
                                        color: palette.onDanger,
                                      ),
                                      onPressed: _isSubmitting
                                          ? null
                                          : () {
                                              setState(() {
                                                _proofPhotoBytes = null;
                                                _proofPhotoName = null;
                                              });
                                            },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'File: ${_proofPhotoName ?? 'pod_photo.jpg'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: CustomButton(
                                  key: const ValueKey('pod_photo_camera'),
                                  label: 'Ambil Foto (Kamera)',
                                  icon: Icons.camera_alt_rounded,
                                  variant: CustomButtonVariant.primary,
                                  onPressed: _isSubmitting
                                      ? null
                                      : () =>
                                            _pickProofPhoto(ImageSource.camera),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: CustomButton(
                                  key: const ValueKey('pod_photo_gallery'),
                                  label: 'Pilih Galeri',
                                  icon: Icons.photo_library_outlined,
                                  variant: CustomButtonVariant.outline,
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _pickProofPhoto(
                                          ImageSource.gallery,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppSurfaceCard(
                      backgroundColor: palette.surfaceMuted,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Tanda Tangan Digital Penerima',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed:
                                    _isSubmitting || _signatureStrokes.isEmpty
                                    ? null
                                    : () {
                                        setState(() {
                                          _signatureStrokes.removeLast();
                                        });
                                      },
                                child: const Text('Undo'),
                              ),
                              TextButton(
                                onPressed:
                                    _isSubmitting || _signatureStrokes.isEmpty
                                    ? null
                                    : () {
                                        setState(() {
                                          _signatureStrokes.clear();
                                          _activeStroke = [];
                                        });
                                      },
                                child: Text(
                                  'Bersihkan',
                                  style: TextStyle(color: palette.danger),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              _canvasSize = Size(constraints.maxWidth, 160);
                              return Container(
                                height: 160,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: _signatureStrokes.isNotEmpty
                                        ? palette.primary
                                        : palette.controlBorder,
                                    width: _signatureStrokes.isNotEmpty
                                        ? 1.8
                                        : 1.2,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(15),
                                  child: GestureDetector(
                                    key: const ValueKey('pod_signature_pad'),
                                    onPanStart: _isSubmitting
                                        ? null
                                        : (details) {
                                            setState(() {
                                              _activeStroke = [
                                                details.localPosition,
                                              ];
                                              _signatureStrokes.add(
                                                _activeStroke,
                                              );
                                            });
                                          },
                                    onPanUpdate: _isSubmitting
                                        ? null
                                        : (details) {
                                            setState(() {
                                              _activeStroke.add(
                                                details.localPosition,
                                              );
                                            });
                                          },
                                    onPanEnd: _isSubmitting
                                        ? null
                                        : (_) {
                                            _activeStroke = [];
                                          },
                                    child: Stack(
                                      children: [
                                        CustomPaint(
                                          size: Size(constraints.maxWidth, 160),
                                          painter: _PodSignaturePainter(
                                            strokes: _signatureStrokes,
                                            strokeColor:
                                                AppColors.lightTextPrimary,
                                            guideColor: AppColors.lightBorder,
                                          ),
                                        ),
                                        if (_signatureStrokes.isEmpty)
                                          const Center(
                                            child: IgnorePointer(
                                              child: Text(
                                                'Tanda tangan pelanggan di area kertas ini',
                                                style: TextStyle(
                                                  color: AppColors.textMuted,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CustomTextField(
                      key: const ValueKey('pod_receiver_name'),
                      controller: _receiverNameController,
                      label: 'Nama Penerima Barang *',
                      hintText: 'Contoh: Pak Yanto (Mandor Proyek)',
                      prefixIcon: Icons.badge_outlined,
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      key: const ValueKey('pod_notes'),
                      controller: _notesController,
                      label: 'Catatan Serah Terima',
                      hintText: 'Kondisi barang saat diterima...',
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: palette.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              child: CustomButton(
                key: const ValueKey('pod_submit_button'),
                label: 'Simpan & Selesaikan Pengiriman (POD)',
                icon: Icons.verified_rounded,
                variant: CustomButtonVariant.executive,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PodSignaturePainter extends CustomPainter {
  const _PodSignaturePainter({
    required this.strokes,
    required this.strokeColor,
    required this.guideColor,
  });

  final List<List<Offset>> strokes;
  final Color strokeColor;
  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final guidePaint = Paint()
      ..color = guideColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(16, size.height - 26),
      Offset(size.width - 16, size.height - 26),
      guidePaint,
    );

    final strokePaint = Paint()
      ..color = strokeColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length < 2) {
        if (stroke.isNotEmpty) {
          canvas.drawCircle(stroke.first, 1.5, strokePaint);
        }
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PodSignaturePainter oldDelegate) => true;
}
