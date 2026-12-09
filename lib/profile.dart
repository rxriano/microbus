import 'dart:convert';
import 'package:flutter/material.dart';

String toArabicDigits(String s) {
  const west = '0123456789';
  const east = '٠١٢٣٤٥٦٧٨٩';
  return s.split('').map((c) {
    final i = west.indexOf(c);
    return i < 0 ? c : east[i];
  }).join();
}

// Arabic-Indic / Persian digits -> Latin (for storage and validation).
String toLatinDigits(String s) {
  const east = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  return s.split('').map((c) {
    var i = east.indexOf(c);
    if (i < 0) i = persian.indexOf(c);
    return i < 0 ? c : '$i';
  }).join();
}

class PlateView extends StatelessWidget {
  final String letters;
  final String digits;
  final double scale;
  const PlateView({
    super.key,
    required this.letters,
    required this.digits,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) {
    // تنسيق الحروف بمسافات خفيفة كأنها على اللوحة الحقيقية
    final l = letters
        .trim()
        .split('')
        .where((c) => c.trim().isNotEmpty)
        .join(' ');
    final d = toArabicDigits(toLatinDigits(digits.trim()));

    // ربع المساحة الحالية = نصف العرض × نصف الارتفاع (مع الحفاظ على دعم scale)
    final width = 125.0 * scale;
    final height = 66.0 * scale;
    final fontSize = 17.0 * scale;

    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      color: Colors.black,
      height: 1.0,
      letterSpacing: 0.4 * scale,
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5 * scale),
                child: Image.asset(
                  'assets/plate/Plate.png',
                  fit: BoxFit.fill,
                ),
              ),
            ),
            // الجزء الأبيض السفلي أسفل الشريط البرتقالي (مصر / EGYPT)
            Positioned(
              left: 3 * scale,
              right: 3 * scale,
              top: height * 0.34,
              bottom: 2 * scale,
              child: Row(
                children: [
                  // النصف الأيسر: الأرقام
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2 * scale),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            d.isEmpty ? '----' : d,
                            style: style,
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // الفاصل الرمادي في منتصف اللوحة؛ ندي هامش بسيط من الجهتين
                  SizedBox(width: 2 * scale),
                  // النصف الأيمن: الحروف
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2 * scale),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Directionality(
                            textDirection: TextDirection.rtl,
                            child: Text(
                              l.isEmpty ? '- - -' : l,
                              style: style,
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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