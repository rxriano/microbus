// Arabic-Indic and Latin digit conversion.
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
