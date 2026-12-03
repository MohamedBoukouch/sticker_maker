import 'dart:typed_data';
import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';
import 'package:ffmpeg_kit_flutter/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter/ffprobe_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/create_controller.dart';
import '../controllers/sticker_editor_controller.dart';
import '../../home/controllers/sticker_history_controller.dart';
import '../../../services/whatsapp_export_service.dart';

class StickerEditorView extends StatefulWidget {
  const StickerEditorView({super.key, this.draft, this.initialMode = 'Regular', this.isCreated = false});
  final CreationItem? draft;
  final String initialMode;
  final bool isCreated;

  @override
  State<StickerEditorView> createState() => _StickerEditorViewState();
}


class _StickerEditorViewState extends State<StickerEditorView>
    with SingleTickerProviderStateMixin {
  final editor = Get.put(StickerEditorController());
  final canvasKey = GlobalKey();
  VideoPlayerController? _video;
  double _trimStartSeconds = 0;
  double _trimEndSeconds = 10;
  bool _exportedVideoHasAudio = false;
  Worker? _mediaPathWorker;
  late final AnimationController _anim;
  static const saveChannel = MethodChannel('stickerly/native_actions');
  static const palette = <Color>[
    Color(0xFF22222B), Colors.white, Color(0xFFED3F62), Color(0xFF7357F5),
    Color(0xFF21A3B6), Color(0xFFFFB52E), Color(0xFF2DAD68),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.draft != null) {
      final payload = Map<String, dynamic>.from(widget.draft!.payload);
      // Backward compatibility: older saved creations stored only a preview and source path.
      if (payload.isEmpty) {
        payload['creationMode'] = widget.draft!.kind == 'video' || widget.draft!.kind == 'gif' ? 'Animated' : 'Regular';
        payload['mediaKind'] = widget.draft!.kind;
        payload['mediaPath'] = widget.draft!.path;
        if (widget.draft!.kind != 'video' && widget.draft!.previewBytes != null) {
          payload['baseImage'] = base64Encode(widget.draft!.previewBytes!);
        }
      }
      editor.restoreDraft(payload);
    } else {
      editor.resetEditor();
      editor.creationMode.value = widget.initialMode;
    }
    _mediaPathWorker =     ever(editor.mediaPath, (_) => _syncVideo());
    ever(editor.mediaKind, (_) => _syncVideo());
    _syncVideo();
    _anim = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  }

  Future<void> _syncVideo() async {
    final path = editor.mediaPath.value;
    if (editor.mediaKind.value == 'video' && path.isNotEmpty) {
      if (_video != null) {
        await _video!.dispose();
        _video = null;
      }
      final controller = VideoPlayerController.file(File(path));
      _video = controller;
      try {
        await controller.initialize();
        final totalSeconds = controller.value.duration.inMilliseconds / 1000.0;
        _trimStartSeconds = 0;
        _trimEndSeconds = totalSeconds.clamp(0.2, 10.0).toDouble();
        if (!mounted || !identical(_video, controller)) {
          await controller.dispose();
          return;
        }
        await controller.setLooping(true);
        await controller.play();
        if (mounted) setState(() {});
      } catch (_) {
        if (identical(_video, controller)) {
          _video = null;
          if (mounted) setState(() {});
        }
        await controller.dispose();
      }
    } else if (_video != null) {
      await _video!.dispose();
      _video = null;
      if (mounted) setState(() {});
    }
  }

  Future<void> _addText() async {
    final result = await Get.dialog<TextLayerDraft>(const TextLayerDialog(), barrierDismissible: true);
    if (!mounted || result == null || result.text.trim().isEmpty) return;
    editor.addText(result.text, color: result.color, size: result.size);
  }

  @override
  void dispose() {
    _mediaPathWorker?.dispose();
    _video?.dispose();
    _anim.dispose();
    super.dispose();
  }

  Future<Uint8List?> _captureCanvas({double pixelRatio = 2}) async {
    final context = canvasKey.currentContext;
    final render = context?.findRenderObject();
    if (render is! RenderRepaintBoundary) return null;
    final image = await render.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }


  Future<void> _saveDraft() async {
    final preview = await _captureCanvas();
    final path = editor.mediaPath.value.isNotEmpty ? editor.mediaPath.value : 'blank-canvas';
    final c = Get.isRegistered<CreateController>()
        ? Get.find<CreateController>()
        : Get.put(CreateController(), permanent: true);
    final payload = editor.serializeDraft();
    if (widget.draft != null) {
      if (widget.isCreated) {
        c.updateCreated(original: widget.draft!, path: path, kind: editor.mediaKind.value, previewBytes: preview, payload: payload);
      } else {
        c.updateDraft(original: widget.draft!, path: path, kind: editor.mediaKind.value, previewBytes: preview, payload: payload);
      }
    } else {
      c.addDraft(path: path, kind: editor.mediaKind.value, title: 'Sticker draft', previewBytes: preview, payload: payload);
    }
  }


  Future<void> _exportSticker() async {
    if (editor.mediaKind.value == 'video' || editor.mediaKind.value == 'gif') {
      await _addAnimatedToWhatsApp();
      return;
    }
    if (!editor.hasMedia && editor.textLayers.isEmpty && editor.imageLayers.isEmpty) {
      Get.snackbar('Sticker Studio', 'Add an image, video or layer first.', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final bytes = await _captureCanvas(pixelRatio: 3);
    if (bytes == null) return;
    try {
      final saved = await saveChannel.invokeMethod<bool>('saveSticker', {'bytes': bytes, 'label': 'Sticker'}) ?? false;
      if (saved) {
        if (Get.isRegistered<CreateController>()) {
          final c = Get.find<CreateController>();
          final path = editor.mediaPath.value.isNotEmpty ? editor.mediaPath.value : 'blank-canvas';
          final payload = editor.serializeDraft();
          if (widget.draft != null && widget.isCreated) {
            c.updateCreated(original: widget.draft!, path: path, kind: editor.mediaKind.value, previewBytes: bytes, payload: payload);
          } else {
            c.addCreated(id: widget.draft?.id, path: path, kind: editor.mediaKind.value, previewBytes: bytes, payload: payload);
          }
          if (Get.isRegistered<StickerHistoryController>()) {
            Get.find<StickerHistoryController>().recordGenerated(label: 'My sticker', previewBytes: bytes, kind: editor.mediaKind.value);
          }
        }
        Get.bottomSheet(
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Sticker saved', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppTheme.ink)),
              const SizedBox(height: 6),
              const Text('Saved to Downloads/Stickerly and My stickers.', style: TextStyle(color: Color(0xFF777586), fontSize: 13)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.chat_rounded, color: AppTheme.purple),
                title: const Text('Share / add to WhatsApp'),
                onTap: () async {
                  Get.back();
                  await saveChannel.invokeMethod<bool>('openStickerlyPack');
                },
              ),
              ListTile(
                leading: const Icon(Icons.done_rounded, color: AppTheme.purple),
                title: const Text('Done'),
                onTap: () => Get.back(),
              ),
            ]),
          ),
          isScrollControlled: true,
        );
      } else {
        Get.snackbar('Export unavailable', 'Native file-saving is not configured. Save your project as a draft for now.', snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 4));
      }
    } on MissingPluginException {
      Get.snackbar('Export unavailable', 'PNG export requires the native saveSticker platform method. You can still save an editable draft.', snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 4));
    } on PlatformException catch (error) {
      Get.snackbar('Export failed', error.message ?? 'Unable to export sticker.', snackPosition: SnackPosition.BOTTOM);
    }
  }


  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (widget.draft == null) {
          await _autoSave();
          if (mounted) navigator.pop();
          return;
        }
        final choice = await Get.dialog<String>(
          AlertDialog(
            title: const Text('Save your changes?'),
            content: const Text('You are editing a saved sticker. Save your updates before leaving?'),
            actions: [
              TextButton(onPressed: () => Get.back(result: 'discard'), child: const Text('Discard changes')),
              TextButton(onPressed: () => Get.back(result: 'cancel'), child: const Text('Keep editing')),
              FilledButton(onPressed: () => Get.back(result: 'save'), child: const Text('Save changes')),
            ],
          ),
          barrierDismissible: false,
        );
        if (!mounted || choice == null || choice == 'cancel') return;
        if (choice == 'save') await _saveDraft();
        if (mounted) navigator.pop();
      },
      child: Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        foregroundColor: AppTheme.ink,
        elevation: 0,
        title: const Text('Sticker editor', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: screenWidth > 800 ? 760 : double.infinity),
          child: Column(children: [
            Expanded(child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _canvas(),
                const SizedBox(height: 14),
                _mediaActions(),
                const SizedBox(height: 14),
                _borderControls(),
                if (editor.mediaKind.value == 'video' && _video != null && _video!.value.isInitialized) ...[
                  const SizedBox(height: 10),
                  _videoControls(),
                ],
                const SizedBox(height: 20),
                _sectionTitle('Layers', trailing: Wrap(spacing: 0, children: [TextButton.icon(onPressed: _addText, icon: const Icon(Icons.text_fields), label: const Text('Text')), TextButton.icon(onPressed: editor.addImageLayer, icon: const Icon(Icons.image_outlined), label: const Text('Image'))])),
                const SizedBox(height: 8),
                _layerList(),
                const SizedBox(height: 20),
                _sectionTitle('Canvas background'),
                const SizedBox(height: 10),
                _backgroundColors(),
                const SizedBox(height: 18),
                const Text('Tip: drag text and image layers directly on the canvas to position them.', style: TextStyle(color: Color(0xFF858391), fontSize: 12, height: 1.4)),
              ]),
            )),
            _bottomActions(),
          ]),
        ),
      )),
    ),
  );
  }


  Future<void> _autoSave() async {
    final bytes = await _captureCanvas(pixelRatio: 2);
    final c = Get.isRegistered<CreateController>()
        ? Get.find<CreateController>()
        : Get.put(CreateController(), permanent: true);
    final path = editor.mediaPath.value.isNotEmpty ? editor.mediaPath.value : 'blank-canvas';
    final payload = editor.serializeDraft();
    if (widget.draft != null && widget.isCreated) {
      c.updateCreated(original: widget.draft!, path: path, kind: editor.mediaKind.value, previewBytes: bytes, payload: payload);
    } else if (widget.draft != null) {
      c.updateDraft(original: widget.draft!, path: path, kind: editor.mediaKind.value, previewBytes: bytes, payload: payload);
    } else {
      // New stickers are stored locally and shown in "My stickers".
      c.addCreated(path: path, kind: editor.mediaKind.value, title: 'My sticker', previewBytes: bytes, payload: payload);
    }
  }


  Widget _canvas() => Obx(() => RepaintBoundary(
    key: canvasKey,
    child: Container(
      height: 350,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: editor.bgColor.value, borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFE5E2ED))),
      child: Stack(alignment: Alignment.center, children: [
        if (editor.imageBytes.value != null)
          _stickerFrame(Image.memory(editor.imageBytes.value!, fit: BoxFit.contain, width: double.infinity, height: double.infinity)),
        if (editor.mediaKind.value == 'video')
          _videoWidget(),
        if (!editor.hasMedia && editor.textLayers.isEmpty && editor.imageLayers.isEmpty)
          const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, size: 54, color: Color(0xFFB7B4C4)), SizedBox(height: 8), Text('Your sticker canvas', style: TextStyle(color: Color(0xFF8A8799), fontWeight: FontWeight.w600))]),
        ...editor.imageLayers.asMap().entries.map((entry) {
          final index = entry.key;
          final layer = entry.value;
          return _animatedLayer(layer.animation, Transform.translate(offset: layer.offset, child: GestureDetector(onPanUpdate: (details) => editor.moveImage(index, details.delta), child: Image.memory(layer.bytes, width: layer.size, height: layer.size, fit: BoxFit.contain))));
        }),
        ...editor.textLayers.asMap().entries.map((entry) {
          final index = entry.key;
          final layer = entry.value;
          return _animatedLayer(layer.animation, Transform.translate(offset: layer.offset, child: GestureDetector(
            onPanUpdate: (details) => editor.moveText(index, details.delta),
            child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(border: editor.selectedLayerIndex.value == index && editor.selectedLayerType.value == 'text' ? Border.all(color: AppTheme.purple, width: 1.4) : null), child: Text(layer.text, textAlign: TextAlign.center, style: TextStyle(color: layer.color, fontSize: layer.size, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.black26, blurRadius: 2)]))),
          )));
        }),
        if (editor.isLoading.value)
          Positioned.fill(
            child: Container(
              color: Colors.black26,
              child: const Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
            ),
          ),
      ]),
    ),
  ));


  Widget _animatedLayer(String type, Widget child) {
    if (type == 'None') return child;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, c) {
        final t = _anim.value * 2 * math.pi;
        double dx = 0, dy = 0, scale = 1, rot = 0;
        double opacity = 1;
        switch (type) {
          case 'Bounce':
            dy = -24 * (t.abs() % 1);
            break;
          case 'Fade':
            opacity = 0.35 + 0.65 * (0.5 + 0.5 * math.cos(t));
            break;
          case 'Slide':
            dx = 30 * math.cos(t);
            break;
          case 'Rotate':
            rot = 0.15 * math.cos(t);
            break;
          case 'Pulse':
            scale = 1 + 0.08 * (0.5 + 0.5 * math.cos(t));
            break;
        }
        return Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.rotate(
              angle: rot,
              child: Transform.scale(scale: scale, child: c),
            ),
          ),
        );
      },
      child: child,
    );
  }

  Widget _stickerFrame(Widget child) => Obx(() => Container(
    padding: EdgeInsets.all(editor.borderEnabled.value ? editor.borderWidth.value : 0),
    decoration: BoxDecoration(
      border: editor.borderEnabled.value ? Border.all(color: editor.borderColor.value, width: editor.borderWidth.value) : null,
      borderRadius: BorderRadius.circular(10),
      boxShadow: editor.borderEnabled.value ? const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))] : null,
    ),
    child: child,
  ));


  Widget _borderControls() => Obx(() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE7E5EF))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Expanded(child: Text('Sticker border', style: TextStyle(fontWeight: FontWeight.w800))), Switch(value: editor.borderEnabled.value, onChanged: editor.setBorderEnabled)]),
      if (editor.borderEnabled.value) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            Colors.white, Colors.black, Colors.red, Colors.blue, Colors.yellow,
            Colors.pink, Colors.purple, Colors.green, Colors.orange, const Color(0xFFB83C3C),
          ].map((color) {
            final selected = editor.borderColor.value == color;
            return GestureDetector(
              onTap: () => editor.setBorderColor(color),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? AppTheme.purple : Colors.black26, width: selected ? 3 : 1),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(children: [OutlinedButton.icon(onPressed: _pickCustomBorderColor, icon: const Icon(Icons.colorize_rounded), label: const Text('Custom color')), const Spacer(), Text('${editor.borderWidth.value.toStringAsFixed(1)} px')]),
        Slider(value: editor.borderWidth.value.clamp(0.5, 12.0), min: 0.5, max: 12, onChanged: editor.setBorderWidth),
      ],
    ]),
  ));


  Future<void> _pickCustomBorderColor() async {
    var selected = editor.borderColor.value;
    var hsv = HSVColor.fromColor(selected);
    final result = await Get.dialog<Color>(StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
      title: const Text('Choose border color'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(height: 44, width: double.infinity, decoration: BoxDecoration(color: selected, borderRadius: BorderRadius.circular(12))),
        const SizedBox(height: 12),
        Row(children: [const Text('Hue'), Expanded(child: Slider(value: hsv.hue, min: 0, max: 360, onChanged: (v) => setDialogState(() { hsv = hsv.withHue(v); selected = hsv.toColor(); }))) ]),
        Row(children: [const Text('Saturation'), Expanded(child: Slider(value: hsv.saturation, min: 0, max: 1, onChanged: (v) => setDialogState(() { hsv = hsv.withSaturation(v); selected = hsv.toColor(); }))) ]),
        Row(children: [const Text('Brightness'), Expanded(child: Slider(value: hsv.value, min: 0, max: 1, onChanged: (v) => setDialogState(() { hsv = hsv.withValue(v); selected = hsv.toColor(); }))) ]),
      ]),
      actions: [TextButton(onPressed: () => Get.back(), child: const Text('Cancel')), FilledButton(onPressed: () => Get.back(result: selected), child: const Text('Apply'))],
    )));
    if (result != null) editor.setBorderColor(result);
  }


  Widget _videoWidget() {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized) {
      return _videoPlaceholder();
    }
    // Social-video sticker preview: framed card, soft shadow and sound badge,
    // matching the reference image. This is a preview treatment only; the video
    // remains the original source and is not falsely exported as animated WebP.
    return Center(
      child: Container(
        margin: const EdgeInsets.all(18),
        padding: EdgeInsets.all(editor.borderEnabled.value ? editor.borderWidth.value + 4 : 0),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F6F2),
          border: editor.borderEnabled.value ? Border.all(color: editor.borderColor.value, width: editor.borderWidth.value) : null,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8)),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Container(
                color: const Color(0xFF20202A),
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: controller.value.size.width,
                    height: controller.value.size.height,
                    child: VideoPlayer(controller),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.all(9),
                decoration: const BoxDecoration(
                  color: Color(0x99000000), shape: BoxShape.circle,
                ),
                child: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 21),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _videoPlaceholder() => Container(
    width: double.infinity, height: double.infinity, color: const Color(0xFF20202A),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.video_file_rounded, color: Colors.white, size: 58),
      const SizedBox(height: 10),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(editor.mediaPath.value.split('/').last, maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
      const SizedBox(height: 6),
      const Text('Video sticker preview • framed style', style: TextStyle(color: Colors.white70, fontSize: 12)),
    ]),
  );


  Widget _videoControls() {
    final video = _video;
    if (video == null || !video.value.isInitialized) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: video,
      builder: (context, _) {
        final value = video.value;
        final durationMs = value.duration.inMilliseconds;
        final positionMs = value.position.inMilliseconds.clamp(0, durationMs > 0 ? durationMs : 1);
        final maxTrimSeconds = math.max(0.2, math.min(10.0, durationMs / 1000.0)).toDouble();
        final trimStart = _trimStartSeconds.clamp(0.0, maxTrimSeconds).toDouble();
        final trimEnd = _trimEndSeconds.clamp(math.min(trimStart + 0.2, maxTrimSeconds), maxTrimSeconds).toDouble();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE7E5EF))),
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => value.isPlaying ? video.pause() : video.play(), icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: AppTheme.purple)),
              const SizedBox(width: 4),
              Expanded(child: VideoProgressIndicator(video, allowScrubbing: true, colors: VideoProgressColors(playedColor: AppTheme.purple, bufferedColor: AppTheme.purple.withValues(alpha: .18), backgroundColor: const Color(0xFFE5E2ED)))),
              const SizedBox(width: 8),
              Text(_time(value.position), style: const TextStyle(fontSize: 11, color: AppTheme.ink)),
            ]),
            Slider(value: durationMs <= 0 ? 0 : positionMs.toDouble(), min: 0, max: durationMs <= 0 ? 1 : durationMs.toDouble(), onChanged: durationMs <= 0 ? null : (v) => video.seekTo(Duration(milliseconds: v.round()))),
            const Align(alignment: Alignment.centerLeft, child: Text('Choose the exact segment used by both the animated sticker and sound video (maximum 10 seconds).', style: TextStyle(fontSize: 11, color: Color(0xFF777586)))),
            RangeSlider(
              min: 0,
              max: maxTrimSeconds,
              divisions: math.max(1, (maxTrimSeconds * 10).round()).toInt(),
              values: RangeValues(trimStart, trimEnd),
              onChanged: (range) => setState(() {
                _trimStartSeconds = range.start;
                _trimEndSeconds = range.end;
              }),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Start ${_trimStartSeconds.toStringAsFixed(1)}s', style: const TextStyle(fontSize: 11, color: AppTheme.ink)),
              Text('End ${_trimEndSeconds.toStringAsFixed(1)}s', style: const TextStyle(fontSize: 11, color: AppTheme.ink)),
            ]),
          ]),
        );
      },
    );
  }


  String _time(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }


  Widget _mediaActions() => Obx(() {
        final animated = editor.creationMode.value == 'Animated';
        return Row(children: [
          if (!animated) ...[
            Expanded(child: _actionButton('Photo', Icons.image_outlined, editor.pickImage)),
            const SizedBox(width: 8),
          ],
          Expanded(child: _actionButton('GIF', Icons.gif_box_outlined, editor.pickGif)),
          const SizedBox(width: 8),
          Expanded(child: _actionButton('Video (10s)', Icons.video_library_outlined, editor.pickVideo)),
        ]);
      });

  Widget _actionButton(String title, IconData icon, VoidCallback action) => OutlinedButton(
    onPressed: action,
    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    child: Column(children: [Icon(icon, size: 20, color: AppTheme.purple), const SizedBox(height: 4), Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))]),
  );


  Widget _sectionTitle(String title, {Widget? trailing}) => Row(children: [
    Expanded(child: Text(title, style: const TextStyle(color: AppTheme.ink, fontWeight: FontWeight.w800, fontSize: 16))),
    if (trailing case Widget t) t,
  ]);


  Widget _layerList() => Obx(() {
    final total = editor.textLayers.length + editor.imageLayers.length;
    if (total == 0) return Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: const Text('No layers yet. Add text or an image overlay.', style: TextStyle(color: Color(0xFF858392), fontSize: 12)));
    return Column(children: [
      for (int index = editor.textLayers.length - 1; index >= 0; index--) _textLayerTile(index),
      for (int index = editor.imageLayers.length - 1; index >= 0; index--) _imageLayerTile(index),
    ]);
  });


  Widget _textLayerTile(int index) {
    final layer = editor.textLayers[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7E5EF)), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.text_fields_rounded, color: AppTheme.purple),
          const SizedBox(width: 8),
          Expanded(child: Text(layer.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
          IconButton(onPressed: () => _editText(index, layer.text), icon: const Icon(Icons.edit_outlined, color: AppTheme.purple)),
          IconButton(onPressed: () => editor.removeText(index), icon: const Icon(Icons.delete_outline, color: Color(0xFFB95B66))),
        ]),
        Row(children: [
          for (final color in palette)
            GestureDetector(onTap: () => editor.setTextColor(index, color), child: Container(width: 24, height: 24, margin: const EdgeInsets.only(right: 7), decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: layer.color == color ? AppTheme.purple : Colors.black12, width: layer.color == color ? 2 : 1)))),
        ]),
        Slider(value: layer.size.clamp(14, 64).toDouble(), min: 14, max: 64, onChanged: (value) => editor.setTextSize(index, value)),
        if (editor.creationMode.value == 'Animated') ...[
          const SizedBox(height: 6),
          _animationChips(layer.animation, (v) => editor.setTextAnimation(index, v)),
        ],
      ]),
    );
  }


  Future<void> _editText(int index, String current) async {
    if (index < 0 || index >= editor.textLayers.length) return;
    final layer = editor.textLayers[index];
    final result = await Get.dialog<TextLayerDraft>(
      TextLayerDialog(initialText: current, initialColor: layer.color, initialSize: layer.size),
      barrierDismissible: true,
    );
    if (!mounted || result == null || index >= editor.textLayers.length || result.text.trim().isEmpty) return;
    editor.updateText(index, result.text);
    editor.setTextColor(index, result.color);
    editor.setTextSize(index, result.size);
  }


  Widget _imageLayerTile(int index) {
    final layer = editor.imageLayers[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7E5EF)), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        Row(children: [const Icon(Icons.image_outlined, color: AppTheme.purple), const SizedBox(width: 8), const Expanded(child: Text('Image layer', style: TextStyle(fontWeight: FontWeight.w700))), IconButton(onPressed: () => editor.removeImage(index), icon: const Icon(Icons.delete_outline, color: Color(0xFFB95B66)))]),
        Slider(value: layer.size.clamp(50, 240).toDouble(), min: 50, max: 240, onChanged: (value) => editor.setImageSize(index, value)),
        if (editor.creationMode.value == 'Animated') ...[
          const SizedBox(height: 6),
          _animationChips(layer.animation, (v) => editor.setImageAnimation(index, v)),
        ],
      ]),
    );
  }


  Widget _animationChips(String current, ValueChanged<String> onChanged) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: ['None', 'Bounce', 'Fade', 'Slide', 'Rotate', 'Pulse'].map((a) {
          final active = current == a;
          return InkWell(
            onTap: () => onChanged(a),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: active ? AppTheme.purple : const Color(0xFFF0EFF5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(a, style: TextStyle(color: active ? Colors.white : AppTheme.ink, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          );
        }).toList(),
      );


  Widget _backgroundColors() => Wrap(
    spacing: 10,
    children: <Color>[
      Colors.white,
      const Color(0xFFF8DDE8),
      const Color(0xFFE0EDFF),
      const Color(0xFFFFF0C8),
      const Color(0xFFE6E2FF),
      const Color(0xFF24242C),
    ].map((color) => GestureDetector(
      onTap: () => editor.setBackground(color),
      child: Obx(() => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: editor.bgColor.value == color ? AppTheme.purple : const Color(0xFFD9D8E1),
            width: editor.bgColor.value == color ? 3 : 1,
          ),
        ),
      )),
    )).toList(),
  );

  Future<void> _addToWhatsApp() async {
    // Video/GIF media must be encoded to an animated WebP and added to the
    // animated pack, otherwise WhatsApp would show a static frame.
    if (editor.mediaKind.value == 'video' || editor.mediaKind.value == 'gif') {
      await _addAnimatedToWhatsApp();
      return;
    }
    final bytes = await _captureCanvas(pixelRatio: 3);
    if (bytes == null) return;
    final status = await WhatsAppExportService.export(
      registerSticker: () async => await saveChannel.invokeMethod<String>(
        'addStickerBytesToWhatsApp',
        {'bytes': bytes, 'label': 'Sticker'},
      ) ?? 'error',
    );
    WhatsAppExportService.showResultMessage(status);
  }

  ({int frames, int durationMs})? _validateAnimatedWebpBytes(Uint8List bytes) {
    if (bytes.length < 30 || bytes.length > 500 * 1024) return null;
    if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF' ||
        String.fromCharCodes(bytes.sublist(8, 12)) != 'WEBP') {
      return null;
    }

    final data = ByteData.sublistView(bytes);
    if (data.getUint32(4, Endian.little) + 8 != bytes.length) return null;
    int u24(int offset) =>
        bytes[offset] | (bytes[offset + 1] << 8) | (bytes[offset + 2] << 16);

    var offset = 12;
    var hasExtendedHeader = false;
    var hasAnimationChunk = false;
    var animationFlag = false;
    var minFrameDuration = 1 << 30;
    var width = 0;
    var height = 0;
    var frames = 0;
    var durationMs = 0;

    while (offset + 8 <= bytes.length) {
      final type = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = data.getUint32(offset + 4, Endian.little);
      final chunkData = offset + 8;
      if (chunkSize > bytes.length || chunkData + chunkSize > bytes.length) {
        return null;
      }
      if (type == 'VP8X') {
        if (chunkSize < 10) return null;
        hasExtendedHeader = true;
        animationFlag = (bytes[chunkData] & 0x02) != 0;
        width = u24(chunkData + 4) + 1;
        height = u24(chunkData + 7) + 1;
      } else if (type == 'ANIM') {
        hasAnimationChunk = true;
      } else if (type == 'ANMF') {
        if (chunkSize < 16) return null;
        frames++;
        final frameDuration = u24(chunkData + 12);
        durationMs += frameDuration;
        if (frameDuration < minFrameDuration) minFrameDuration = frameDuration;
      }
      offset = chunkData + chunkSize + (chunkSize.isOdd ? 1 : 0);
    }

    if (!hasExtendedHeader ||
        !hasAnimationChunk ||
        !animationFlag ||
        frames < 2 ||
        minFrameDuration < 8 ||
        width != 512 ||
        height != 512 ||
        durationMs <= 0 ||
        durationMs > 10000) {
      return null;
    }
    return (frames: frames, durationMs: durationMs);
  }

  Future<Uint8List?> _encodeAnimatedWebp(String input, {required double startSeconds, required double endSeconds}) async {
    final dir = await getTemporaryDirectory();
    final out = File('${dir.path}/tasticker_${DateTime.now().microsecondsSinceEpoch}.webp');
    final logFile = File('${dir.path}/ffmpeg_last_log.txt');

    Future<bool> run({
      required int quality,
      required int fps,
    }) async {
      final args = <String>[
        '-y',
        '-threads', '1',
        '-i', input,
        '-ss', startSeconds.toStringAsFixed(3),
        '-t', (endSeconds - startSeconds).toStringAsFixed(3),
        '-vf',
        'fps=$fps,scale=512:512:force_original_aspect_ratio=decrease,'
            'pad=512:512:(ow-iw)/2:(oh-ih)/2:color=black@0,format=yuva420p',
        '-an',
        '-c:v', 'libwebp_anim',
        '-lossless', '0',
        '-quality', '$quality',
        '-loop', '0',
        '-vsync', '0',
        out.path,
      ];
      try {
        final session = await FFmpegKit.executeWithArguments(args);
        final rc = await session.getReturnCode();
        final state = await session.getState();
        final fail = await session.getFailStackTrace();
        final logs = await session.getAllLogsAsString();
        await logFile.writeAsString(
          'rc=$rc\nstate=$state\nfail=$fail\nargs=${args.join(' ')}\n$logs',
        );
        return rc != null && rc.isValueSuccess() && await out.exists();
      } catch (e) {
        try {
          await logFile.writeAsString('EXCEPTION $e');
        } catch (_) {}
        return false;
      }
    }

    try {
      // Retry with lower quality/frame rate, never with a shorter clip.
      final attempts = <({int quality, int fps})>[
        (quality: 55, fps: 15),
        (quality: 42, fps: 12),
        (quality: 30, fps: 10),
      ];
      for (final attempt in attempts) {
        if (await out.exists()) await out.delete();
        final ok = await run(quality: attempt.quality, fps: attempt.fps);
        if (!ok) continue;

        final length = await out.length();
        if (length == 0 || length > 500 * 1024) continue;

        final header = await out.open();
        final prefix = await header.read(12);
        await header.close();
        if (prefix.length != 12 ||
            String.fromCharCodes(prefix.sublist(0, 4)) != 'RIFF' ||
            String.fromCharCodes(prefix.sublist(8, 12)) != 'WEBP') {
          continue;
        }

        final bytes = await out.readAsBytes();
        if (_validateAnimatedWebpBytes(bytes) == null) continue;
        return bytes;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (await out.exists()) {
        try {
          await out.delete();
        } catch (_) {}
      }
    }
  }

  Future<File?> _exportSoundEnabledMp4(
    String input, {
    required double startSeconds,
    required double endSeconds,
  }) async {
    final durationSeconds = endSeconds - startSeconds;
    if (startSeconds < 0 || durationSeconds <= 0 || durationSeconds > 10.01) {
      Get.snackbar('Invalid trim range', 'Choose a video segment between 0 and 10 seconds.');
      return null;
    }
    final sourceProbe = await FFprobeKit.getMediaInformation(input);
    final sourceInfo = sourceProbe.getMediaInformation();
    final sourceReturnCode = await sourceProbe.getReturnCode();
    if (sourceReturnCode == null || !sourceReturnCode.isValueSuccess() || sourceInfo == null) {
      Get.snackbar('Video inspection failed', 'TASticker could not inspect the selected video before exporting.');
      return null;
    }
    final sourceHasAudio = sourceInfo.getStreams().any((stream) => stream.getType() == 'audio');
    _exportedVideoHasAudio = false;
    final dir = await getTemporaryDirectory();
    final output = File('${dir.path}/tasticker_sound_${DateTime.now().microsecondsSinceEpoch}.mp4');
    final args = <String>[
      '-y', '-threads', '2', '-i', input,
      '-ss', startSeconds.toStringAsFixed(3),
      '-t', durationSeconds.toStringAsFixed(3),
      '-map', '0:v:0', '-map', '0:a?',
      '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20',
      '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '128k',
      '-movflags', '+faststart', output.path,
    ];
    try {
      final session = await FFmpegKit.executeWithArguments(args);
      final rc = await session.getReturnCode();
      if (rc == null || !rc.isValueSuccess() || !await output.exists() || await output.length() == 0) {
        final logs = await session.getAllLogsAsString();
        final lines = (logs ?? '').split('\n').where((line) => line.trim().isNotEmpty).toList();
        throw StateError(lines.isEmpty ? 'FFmpeg MP4 export failed' : lines.last);
      }
      // Confirm the MP4 container has a video stream before reporting success.
      final outputProbe = await FFprobeKit.getMediaInformation(output.path);
      final outputInfo = outputProbe.getMediaInformation();
      final outputCode = await outputProbe.getReturnCode();
      if (outputCode == null || !outputCode.isValueSuccess() || outputInfo == null) {
        throw StateError('The exported MP4 failed media validation.');
      }
      final outputHasVideo = outputInfo.getStreams().any((stream) => stream.getType() == 'video');
      final outputHasAudio = outputInfo.getStreams().any((stream) => stream.getType() == 'audio');
      if (!outputHasVideo) throw StateError('The exported MP4 has no video stream.');
      if (sourceHasAudio && !outputHasAudio) {
        throw StateError('The source contains audio, but the exported MP4 does not.');
      }
      _exportedVideoHasAudio = sourceHasAudio && outputHasAudio;
      return output;
    } catch (error) {
      if (await output.exists()) await output.delete();
      Get.snackbar('Video export failed', 'The animated WebP may still be available, but the sound video could not be prepared: $error', snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 7));
      return null;
    }
  }

  Future<void> _addAnimatedToWhatsApp() async {
    final path = editor.mediaPath.value;
    if (path.isEmpty || path == 'blank-canvas') {
      Get.snackbar('Sticker', 'Pick a video or GIF first.', snackPosition: SnackPosition.BOTTOM);
      return;
    }
    Get.snackbar(
      'Sticker',
      'Encoding and validating animated WebP…',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 2),
    );

    final isVideoSource = editor.mediaKind.value == 'video';
    final startSeconds = isVideoSource ? _trimStartSeconds : 0.0;
    final endSeconds = isVideoSource ? _trimEndSeconds : 10.0;
    final bytes = await _encodeAnimatedWebp(path, startSeconds: startSeconds, endSeconds: endSeconds);
    if (bytes == null) {
      String reason = '';
      try {
        final dir = await getTemporaryDirectory();
        final logFile = File('${dir.path}/ffmpeg_last_log.txt');
        if (await logFile.exists()) {
          final txt = await logFile.readAsString();
          reason = txt.trim().split('\n').lastWhere((l) => l.trim().isNotEmpty, orElse: () => '');
          if (reason.length > 180) reason = reason.substring(reason.length - 180);
        }
      } catch (_) {}
      Get.snackbar(
        'Animated export failed',
        'The generated WebP did not pass animation validation. No static fallback was exported. ${reason.isEmpty ? '' : reason}',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 8),
      );
      return;
    }

    // Validate the exact generated bytes, not the source video/GIF.
    final info = _validateAnimatedWebpBytes(bytes);
    if (info == null || info.frames < 2 || info.durationMs <= 0 || info.durationMs > 10000) {
      Get.snackbar(
        'Validation failed',
        'The generated file is not a valid multi-frame 512×512 animated WebP. Nothing was exported.',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 6),
      );
      return;
    }
    if (!mounted) return;
    final soundVideo = editor.mediaKind.value == 'video'
        ? await _exportSoundEnabledMp4(path, startSeconds: startSeconds, endSeconds: endSeconds)
        : null;
    if (!mounted) return;
    Get.bottomSheet(
      _AnimatedStickerResult(
        bytes: bytes,
        sourcePath: path,
        soundVideoPath: soundVideo?.path,
        soundHasAudio: _exportedVideoHasAudio,
        kind: editor.mediaKind.value,
        frames: info.frames,
        durationMs: info.durationMs,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  Future<void> _downloadSticker() async {
    if (editor.mediaKind.value == 'video' || editor.mediaKind.value == 'gif') {
      await _addAnimatedToWhatsApp();
      return;
    }
    final bytes = await _captureCanvas(pixelRatio: 3);
    if (bytes == null) return;
    try {
      final ok = await saveChannel.invokeMethod<bool>(
            'saveSticker',
            {'bytes': bytes, 'label': 'Sticker'},
          ) ??
          false;
      Get.snackbar(
        'Sticker',
        ok ? 'Saved to Downloads/Stickerly.' : 'Could not save the sticker.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (_) {
      Get.snackbar('Sticker', 'Could not save the sticker.',
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Widget _bottomActions() => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
    decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE9E7F0)))),
    child: Row(children: [
      Expanded(
        child: FilledButton.icon(
          onPressed: _addToWhatsApp,
          icon: const Icon(Icons.chat_rounded),
          label: const Text('Add to WhatsApp'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF25D366),
            minimumSize: const Size(0, 50),
          ),
        ),
      ),
      const SizedBox(width: 10),
      SizedBox(
        width: 54,
        height: 50,
        child: OutlinedButton(
          onPressed: _exportSticker,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Icon(Icons.save_rounded, color: Color(0xFF25D366)),
        ),
      ),
    ]),
  );
}


class TextLayerDraft {
  const TextLayerDraft({required this.text, required this.color, required this.size});
  final String text;
  final Color color;
  final double size;
}


class TextLayerDialog extends StatefulWidget {
  const TextLayerDialog({super.key, this.initialText = '', this.initialColor = Colors.black, this.initialSize = 30});
  final String initialText;
  final Color initialColor;
  final double initialSize;
  @override
  State<TextLayerDialog> createState() => _TextLayerDialogState();
}


class _TextLayerDialogState extends State<TextLayerDialog> {
  late final TextEditingController _textController;
  late final FocusNode _focusNode;
  late Color _color;
  late double _size;
  static const _colors = [Color(0xFF22222B), Colors.white, Color(0xFFED3F62), Color(0xFF7357F5), Color(0xFF21A3B6), Color(0xFFFFB52E), Color(0xFF2DAD68)];
  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialText);
    _focusNode = FocusNode();
    _color = widget.initialColor;
    _size = widget.initialSize.clamp(14, 64).toDouble();
  }
  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }
  void _submit() => Get.back(result: TextLayerDraft(text: _textController.text, color: _color, size: _size));
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initialText.isEmpty ? 'Add text layer' : 'Edit text layer'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(controller: _textController, focusNode: _focusNode, autofocus: true, maxLength: 80, maxLines: 3, decoration: const InputDecoration(hintText: 'Enter sticker text', border: OutlineInputBorder())),
      const SizedBox(height: 16),
      const Text('Text color', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: _colors.map((color) => InkWell(
          onTap: () => setState(() => _color = color),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: _color == color ? AppTheme.purple : Colors.black12, width: _color == color ? 3 : 1),
            ),
          ),
        )).toList(),
      ),
      const SizedBox(height: 12),
      Row(children: [const Text('Size'), const Spacer(), Text(_size.round().toString())]),
      Slider(value: _size, min: 14, max: 64, onChanged: (value) => setState(() => _size = value)),
    ])),
    actions: [TextButton(onPressed: () => Get.back(), child: const Text('Cancel')), FilledButton(onPressed: _submit, child: Text(widget.initialText.isEmpty ? 'Add' : 'Save'))],
  );
}


class _AnimatedStickerResult extends StatefulWidget {
  const _AnimatedStickerResult({
    required this.bytes,
    required this.sourcePath,
    this.soundVideoPath,
    this.soundHasAudio = false,
    required this.kind,
    required this.frames,
    required this.durationMs,
  });
  final Uint8List bytes;
  final String sourcePath;
  final String? soundVideoPath;
  final bool soundHasAudio;
  final String kind;
  final int frames;
  final int durationMs;

  @override
  State<_AnimatedStickerResult> createState() => _AnimatedStickerResultState();
}

class _AnimatedStickerResultState extends State<_AnimatedStickerResult> {
  static const _channel = MethodChannel('stickerly/native_actions');
  bool _busy = false;
  bool _previewPlaying = true;
  VideoPlayerController? _soundVideo;
  int _collectionCount = 0;

  @override
  void initState() {
    super.initState();
    _refreshCollectionCount();
    final path = widget.soundVideoPath;
    if (path != null) {
      _soundVideo = VideoPlayerController.file(File(path))..initialize().then((_) { if (mounted) setState(() {}); });
    }
  }

  Future<void> _refreshCollectionCount() async {
    try {
      final count = await _channel.invokeMethod<int>('getAnimatedStickerCollectionCount') ?? 0;
      if (mounted) setState(() => _collectionCount = count);
    } catch (_) {
      if (mounted) setState(() => _collectionCount = 0);
    }
  }

  @override
  void dispose() {
    _soundVideo?.dispose();
    super.dispose();
  }

  String get _sizeLabel {
    final kb = widget.bytes.length / 1024;
    return kb >= 1024 ? '${(kb / 1024).toStringAsFixed(2)} MB' : '${kb.toStringAsFixed(1)} KB';
  }

  String get _durationLabel {
    final s = widget.durationMs / 1000;
    return s > 0 ? '${s.toStringAsFixed(1)}s' : '—';
  }

  Future<void> _addToWhatsApp() async {
    if (_busy || WhatsAppExportService.isBusy) return;
    setState(() => _busy = true);
    try {
      final status = await WhatsAppExportService.export(
        loadingTitle: 'Preparing your animated sticker...',
        registerSticker: () async => await _channel.invokeMethod<String>(
          'addAnimatedStickerBytesToWhatsApp',
          {'bytes': widget.bytes, 'label': 'Sticker'},
        ) ?? 'error',
      );
      await _refreshCollectionCount();
      WhatsAppExportService.showResultMessage(status);
      if (status == 'ok' && mounted) Get.back();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final response = await _channel.invokeMapMethod<String, dynamic>(
        'saveAnimatedStickerToCollection',
        {'bytes': widget.bytes},
      );
      final ok = response?['saved'] == true;
      final count = response?['count'] as int? ?? _collectionCount;
      if (mounted) setState(() => _collectionCount = count);
      Get.snackbar(
        'Animated sticker collection',
        ok ? 'Saved. Collection: $count / 30. WhatsApp import unlocks at 3 stickers.' : (response?['error']?.toString() ?? 'Could not save the sticker.'),
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 4),
      );
    } catch (_) {
      Get.snackbar('Sticker', 'Could not save the sticker.', snackPosition: SnackPosition.BOTTOM);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/sticker_share_${DateTime.now().millisecondsSinceEpoch}.webp');
    await f.writeAsBytes(widget.bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'Animated sticker'));
  }

  Future<void> _prepareSoundStickerInWhatsApp() async {
    final path = widget.soundVideoPath;
    if (path == null || !await File(path).exists()) {
      Get.snackbar('Video unavailable', 'The sound-enabled MP4 was not exported.');
      return;
    }
    setState(() => _busy = true);
    try {
      final saved = await _channel.invokeMapMethod<String, dynamic>(
        'saveVideoToGallery',
        {'path': path, 'displayName': 'TASticker_sound_${DateTime.now().millisecondsSinceEpoch}.mp4'},
      );
      if (saved?['saved'] != true) {
        throw StateError(saved?['error']?.toString() ?? 'Could not save video to the gallery.');
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Video ready for WhatsApp'),
          content: Text(
            'Saved to Movies/TASticker as ${saved?['displayName'] ?? 'a video file'}.\n\n'
            '1. Open WhatsApp and enter a chat.\n'
            '2. Open the sticker panel and look for Create / +.\n'
            '3. If your WhatsApp version offers video stickers, choose this saved video.\n'
            '4. Enable the sound option and choose original audio if shown.\n'
            '5. Preview and send from WhatsApp.\n\n'
            'This native option is account/version dependent. If Create or the sound option is missing, update WhatsApp and try again later.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Later')),
            FilledButton.icon(
              onPressed: () async {
                Navigator.pop(dialogContext);
                try {
                  final opened = await _channel.invokeMethod<bool>('openWhatsApp') ?? false;
                  if (!opened && mounted) Get.snackbar('WhatsApp not found', 'Install WhatsApp or WhatsApp Business to continue.');
                } on PlatformException catch (e) {
                  if (mounted) Get.snackbar('Could not open WhatsApp', e.message ?? 'Try opening WhatsApp manually.');
                }
              },
              icon: const Icon(Icons.chat),
              label: const Text('Open WhatsApp'),
            ),
          ],
        ),
      );
    } catch (error) {
      Get.snackbar('Could not prepare video', error.toString(), snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 5));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = TickerMode(
      enabled: _previewPlaying,
      child: Image.memory(
        widget.bytes,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const Center(
          child: Text('Generated animation preview could not be decoded'),
        ),
      ),
    );
    return Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Animated sticker ready', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppTheme.ink)),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(16), child: Container(height: 220, color: const Color(0xFFF2F1F7), child: Center(child: preview))),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() => _previewPlaying = !_previewPlaying),
              icon: Icon(_previewPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
              label: Text(_previewPlaying ? 'Pause preview' : 'Play preview'),
            ),
          ),
          const SizedBox(height: 4),
          Row(children: [
            _chip(Icons.movie_filter_outlined, '${widget.frames} frames'),
            const SizedBox(width: 8),
            _chip(Icons.timer_outlined, _durationLabel),
            const SizedBox(width: 8),
            _chip(Icons.sd_storage_outlined, _sizeLabel),
          ]),
          const SizedBox(height: 8),
          const Text('WhatsApp sticker: animated WebP • 512×512 • silent (no audio)', style: TextStyle(color: Color(0xFF777586), fontSize: 12)),
          if (widget.soundVideoPath != null) ...[
            const SizedBox(height: 14),
            const Text('Original video with sound', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.ink)),
            const SizedBox(height: 8),
            if (_soundVideo?.value.isInitialized == true)
              ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: _soundVideo!.value.aspectRatio, child: VideoPlayer(_soundVideo!)))
            else
              const SizedBox(height: 72, child: Center(child: CircularProgressIndicator())),
            Row(children: [
              IconButton(onPressed: _soundVideo?.value.isInitialized == true ? () { setState(() { _soundVideo!.value.isPlaying ? _soundVideo!.pause() : _soundVideo!.play(); }); } : null, icon: Icon(_soundVideo?.value.isPlaying == true ? Icons.pause_circle : Icons.play_circle, color: AppTheme.purple)),
              Expanded(child: Text(widget.soundHasAudio ? 'MP4 • original audio preserved' : 'MP4 • source has no audio track', style: const TextStyle(fontSize: 11))),
            ]),
            FilledButton.icon(
              onPressed: _busy ? null : _prepareSoundStickerInWhatsApp,
              icon: const Icon(Icons.graphic_eq_rounded),
              label: const Text('Prepare sound sticker in WhatsApp'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366), minimumSize: const Size(0, 48)),
            ),
          ],
          const SizedBox(height: 10),
          Text('Animated stickers saved: $_collectionCount', style: const TextStyle(color: AppTheme.ink, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Save stickers individually at any time. WhatsApp packs require 3–30 valid stickers.', style: TextStyle(color: Color(0xFF777586), fontSize: 11)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: (_busy || _collectionCount < 3) ? null : _addToWhatsApp,
            icon: const Icon(Icons.chat_rounded),
            label: Text(_collectionCount < 3 ? 'WhatsApp needs ${3 - _collectionCount} more' : 'Add to WhatsApp'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366), minimumSize: const Size(0, 50)),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _save, icon: const Icon(Icons.bookmark_add_outlined), label: const Text('Save to collection'))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _share, icon: const Icon(Icons.share_rounded), label: const Text('Share WebP'))),
          ]),
        ]),
      ),
    );
  }

  Widget _chip(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: const Color(0xFFF0EFF5), borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: AppTheme.purple), const SizedBox(width: 5), Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.ink))]),
  );
}
