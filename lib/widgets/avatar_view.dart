// Round profile photo.
import 'dart:convert';

import 'package:flutter/material.dart';

// The photo is decoded once and reused until it changes. Decoding it again on
// every rebuild made the picture flash each time a seat was tapped.
String _lastB64 = '';
ImageProvider? _lastImg;

ImageProvider? _photoImage(String b64) {
  if (b64.isEmpty) return null;
  if (b64 != _lastB64) {
    _lastB64 = b64;
    try {
      _lastImg = MemoryImage(base64Decode(b64));
    } catch (_) {
      _lastImg = null;
    }
  }
  return _lastImg;
}

class AvatarView extends StatelessWidget {
  final String photoB64;
  final double radius;
  const AvatarView({super.key, required this.photoB64, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final img = _photoImage(photoB64);
    return CircleAvatar(
      radius: radius,
      backgroundImage: img,
      child: img == null ? Icon(Icons.person, size: radius) : null,
    );
  }
}
