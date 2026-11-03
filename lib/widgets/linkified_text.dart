import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Renders message text with tappable spans for auto-detected URLs,
/// emails and phone numbers (the "message text actions" UX WhatsApp
/// rolled out in Nov 2026: URLs open in the browser, emails in the
/// mail app, phone numbers in the dialer).
///
/// All link launches are fire-and-forget: a launch failure never
/// surfaces an error to the user, it just does nothing.
class LinkifiedText extends StatefulWidget {
  const LinkifiedText({
    super.key,
    required this.text,
    this.style,
  });

  final String text;
  final TextStyle? style;

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  static const Color _linkColor = Color(0xFF53bdeb); // WhatsApp link blue

  /// URL (http(s):// or www.) | email | phone (leading + or 10+ digits
  /// with optional separators). URL alternative comes first so a URL
  /// containing digits is not re-matched as a phone number.
  static final RegExp _pattern = RegExp(
    r'((?:https?://|www\.)[^\s<>"]+)'
    r'|([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,})'
    r'|(\+\d[\d\s\-.()]*\d|\b\d[\d\s\-.()]{8,}\d\b)'
  );

  /// Punctuation that may trail a matched URL but is not part of it.
  /// Plain characters (no regex) so the source needs no quote-escaping:
  /// a raw Dart string cannot contain its own quote character.
  static const String _punctTail = ".,;:!?)]'‘’“”" + '"';

  final List<TapGestureRecognizer> _recognizers =
      <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final TapGestureRecognizer r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    super.dispose();
  }

  TextStyle get _linkStyle =>
      (widget.style ?? const TextStyle()).copyWith(
        color: _linkColor,
        decoration: TextDecoration.underline,
      );

  /// Strips trailing punctuation from a URL match.
  static String _trimTail(String s) {
    int end = s.length;
    while (end > 0 && _punctTail.contains(s[end - 1])) {
      end--;
    }
    return s.substring(0, end);
  }

  /// Removes spaces/dashes/parens from a phone match for the tel: URI.
  static String _cleanPhone(String s) {
    const String junk = ' -().' + String.fromCharCode(9);
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final String c = s[i];
      if (!junk.contains(c)) sb.write(c);
    }
    return sb.toString();
  }

  Uri? _targetFor(Match m) {
    final String url = m.group(1) ?? '';
    if (url.isNotEmpty) {
      final String trimmed = _trimTail(url);
      if (trimmed.isEmpty) return null;
      final String withScheme = trimmed.toLowerCase().startsWith('http')
          ? trimmed
          : 'https://$trimmed';
      return Uri.tryParse(withScheme);
    }
    final String email = m.group(2) ?? '';
    if (email.isNotEmpty) {
      final String trimmed = _trimTail(email);
      if (trimmed.isEmpty) return null;
      return Uri.tryParse('mailto:$trimmed');
    }
    final String phone = m.group(3) ?? '';
    if (phone.isNotEmpty) {
      final String cleaned = _cleanPhone(phone);
      if (cleaned.isEmpty) return null;
      return Uri.tryParse('tel:$cleaned');
    }
    return null;
  }

  void _launch(Match m) {
    final Uri? target = _targetFor(m);
    if (target == null) return;
    unawaited(
      launchUrl(target, mode: LaunchMode.externalApplication)
          .then((bool ok) => ok)
          .catchError((Object _) => false),
    );
  }

  List<TextSpan> _spans() {
    final List<TextSpan> spans = <TextSpan>[];
    final String text = widget.text;
    final TextStyle? style = widget.style;
    int cursor = 0;
    for (final Match m in _pattern.allMatches(text)) {
      // URLs may carry trailing punctuation matched by the pattern;
      // keep it tappable-free so the launched URL is clean.
      String matched = m.group(0) ?? '';
      String plainTail = '';
      if (m.group(1) != null) {
        final String t = _trimTail(matched);
        plainTail = matched.substring(t.length);
        matched = t;
      }
      if (matched.isEmpty) {
        continue;
      }
      if (m.start > cursor) {
        spans.add(TextSpan(
          text: text.substring(cursor, m.start),
          style: style,
        ));
      }
      cursor = m.start + (m.group(0) ?? '').length;
      final TapGestureRecognizer recognizer = TapGestureRecognizer()
        ..onTap = () => _launch(m);
      _recognizers.add(recognizer);
      spans.add(TextSpan(
        text: matched,
        style: _linkStyle,
        recognizer: recognizer,
      ));
      if (plainTail.isNotEmpty) {
        spans.add(TextSpan(text: plainTail, style: style));
      }
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: style));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final String text = widget.text;
    if (text.isEmpty || !_pattern.hasMatch(text)) {
      return Text(text, style: widget.style);
    }
    for (final TapGestureRecognizer r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    return Text.rich(
      TextSpan(children: _spans()),
    );
  }
}
