import 'dart:convert';
import 'package:http/http.dart' as http;

class LinkInfo {
  final String? title;
  final String? image;
  const LinkInfo(this.title, this.image);
}

String _unescape(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&apos;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .trim();

/// Récupère le titre et l'image d'un produit à partir de son lien (balises Open Graph).
Future<LinkInfo> fetchLinkInfo(String rawUrl) async {
  final url = rawUrl.trim();
  final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
  final res = await http.get(uri, headers: {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36',
    'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.5',
  }).timeout(const Duration(seconds: 12));

  var body = utf8.decode(res.bodyBytes, allowMalformed: true);
  if (body.length > 400000) body = body.substring(0, 400000);

  String? meta(String prop) {
    final a = RegExp(
      '<meta[^>]+(?:property|name)=["\']$prop["\'][^>]*content=["\']([^"\']*)["\']',
      caseSensitive: false,
    ).firstMatch(body);
    if (a != null) return _unescape(a.group(1)!);
    final b = RegExp(
      '<meta[^>]+content=["\']([^"\']*)["\'][^>]*(?:property|name)=["\']$prop["\']',
      caseSensitive: false,
    ).firstMatch(body);
    return b == null ? null : _unescape(b.group(1)!);
  }

  String? title = meta('og:title') ?? meta('twitter:title');
  if (title == null || title.isEmpty) {
    final t = RegExp('<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true)
        .firstMatch(body);
    title = t == null ? null : _unescape(t.group(1)!);
  }

  String? image = meta('og:image') ?? meta('twitter:image');
  if (image != null && image.isNotEmpty) {
    image = uri.resolve(image).toString();
  } else {
    image = null;
  }
  return LinkInfo(title, image);
}
