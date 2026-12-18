// Crop screen for the profile photo.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// Opens the crop screen for a picked picture. Returns a square JPEG,
/// or null if the person backed out.
Future<Uint8List?> cropAvatar(BuildContext context, Uint8List bytes) =>
    Navigator.push<Uint8List>(
      context,
      MaterialPageRoute(
          fullscreenDialog: true, builder: (_) => AvatarCropScreen(bytes)),
    );

// Like WhatsApp / Facebook: the picture moves under a fixed circle.
// Drag to move, pinch (or double-tap) to zoom. The saved picture is the
// square around the circle; AvatarView shows it round.
class AvatarCropScreen extends StatefulWidget {
  final Uint8List bytes;
  const AvatarCropScreen(this.bytes, {super.key});
  @override
  State<AvatarCropScreen> createState() => _AvatarCropScreenState();
}

class _AvatarCropScreenState extends State<AvatarCropScreen> {
  static const _outSize = 512; // saved picture, in pixels
  static const _maxZoom = 5.0;

  ui.Image? _img;
  bool _failed = false;
  bool _busy = false;

  double _side = 0; // the crop square on screen
  double _minScale = 1; // the picture just covers the square
  double _scale = 1;
  Offset _offset = Offset.zero; // picture's top-left inside the square

  double _startScale = 1;
  Offset _startOffset = Offset.zero;
  Offset _startFocal = Offset.zero;
  Offset _tap = Offset.zero;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _img = frame.image);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _img?.dispose();
    super.dispose();
  }

  // Fit the picture so it covers the square, centred.
  void _fit(double side) {
    final im = _img!;
    _side = side;
    _minScale = side / math.min(im.width, im.height);
    _scale = _minScale;
    _offset = Offset(
        (side - im.width * _scale) / 2, (side - im.height * _scale) / 2);
  }

  // Never let an empty gap show inside the square.
  Offset _clamp(Offset o, double s) {
    final im = _img!;
    final minX = math.min(_side - im.width * s, 0.0);
    final minY = math.min(_side - im.height * s, 0.0);
    return Offset(o.dx.clamp(minX, 0.0), o.dy.clamp(minY, 0.0));
  }

  // Zoom to [s] keeping the picture point under [focal] where it is.
  void _zoomAround(Offset focal, Offset fromOffset, double fromScale, double s) {
    final p = (focal - fromOffset) / fromScale;
    _scale = s;
    _offset = _clamp(focal - p * s, s);
  }

  void _onStart(ScaleStartDetails d) {
    _startScale = _scale;
    _startOffset = _offset;
    _startFocal = d.localFocalPoint;
  }

  void _onUpdate(ScaleUpdateDetails d) {
    final s = (_startScale * d.scale)
        .clamp(_minScale, _minScale * _maxZoom)
        .toDouble();
    setState(() {
      final p = (_startFocal - _startOffset) / _startScale;
      _scale = s;
      _offset = _clamp(d.localFocalPoint - p * s, s);
    });
  }

  void _doubleTap() {
    final zoomedIn = _scale > _minScale * 1.01;
    setState(() => _zoomAround(
        _tap, _offset, _scale, zoomedIn ? _minScale : _minScale * 2.5));
  }

  Future<void> _done() async {
    final im = _img;
    if (im == null || _busy) return;
    setState(() => _busy = true);
    try {
      final src = Rect.fromLTWH(-_offset.dx / _scale, -_offset.dy / _scale,
          _side / _scale, _side / _scale);
      final n = math.max(1, math.min(_outSize, src.width.round()));
      final rec = ui.PictureRecorder();
      Canvas(rec).drawImageRect(
          im,
          src,
          Rect.fromLTWH(0, 0, n.toDouble(), n.toDouble()),
          Paint()..filterQuality = FilterQuality.high);
      final pic = rec.endRecording();
      final cropped = await pic.toImage(n, n);
      pic.dispose();
      final data = await cropped.toByteData(format: ui.ImageByteFormat.rawRgba);
      cropped.dispose();
      final jpg = img.encodeJpg(
        img.Image.fromBytes(
            width: n,
            height: n,
            bytes: data!.buffer,
            numChannels: 4,
            order: img.ChannelOrder.rgba),
        quality: 85,
      );
      if (!mounted) return;
      Navigator.pop(context, jpg);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تعذّر قص الصورة')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final im = _img;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('تعديل الصورة'),
        actions: [
          TextButton(
            onPressed: im == null || _busy ? null : _done,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('تم',
                    style: TextStyle(color: Colors.white, fontSize: 17)),
          ),
        ],
      ),
      body: _failed
          ? const Center(
              child: Text('تعذّر فتح الصورة',
                  style: TextStyle(color: Colors.white)))
          : im == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(builder: (context, c) {
                  final side = math.min(c.maxWidth, c.maxHeight - 60) - 32;
                  if (side != _side) _fit(side);
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: side,
                        height: side,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: _onStart,
                          onScaleUpdate: _onUpdate,
                          onDoubleTapDown: (d) => _tap = d.localPosition,
                          onDoubleTap: _doubleTap,
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned(
                                left: _offset.dx,
                                top: _offset.dy,
                                width: im.width * _scale,
                                height: im.height * _scale,
                                child: RawImage(
                                    image: im,
                                    fit: BoxFit.fill,
                                    filterQuality: FilterQuality.medium),
                              ),
                              const Positioned.fill(
                                child: IgnorePointer(
                                    child: CustomPaint(painter: _CircleMask())),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text('حرّك الصورة، وكبّرها بصباعين',
                          style: TextStyle(color: Colors.white70)),
                    ],
                  );
                }),
    );
  }
}

// Darkens the corners so only the circle stays clear.
class _CircleMask extends CustomPainter {
  const _CircleMask();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final shade = Path.combine(
        PathOperation.difference, Path()..addRect(r), Path()..addOval(r));
    canvas.drawPath(shade, Paint()..color = const Color(0x99000000));
    canvas.drawOval(
        r.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white70);
  }

  @override
  bool shouldRepaint(_CircleMask old) => false;
}
