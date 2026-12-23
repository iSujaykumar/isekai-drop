import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../engine/core/send_source.dart';
import 'transfer_engine.dart' show formatBytes;

/// Lightweight local Wi-Fi HTTP download server for "Share via Link".
///
/// Serves only the explicitly staged [files] under a random unguessable token
/// path so any device on the same Wi-Fi can download them with a browser —
/// no Isekai Drop install required. Always stopped cleanly on cancel/close.
class LinkShareServer {
  LinkShareServer._(this._server, this._files, this.token, this.host);

  final HttpServer _server;
  final List<SendSource> _files;
  final String token;
  final String host;
  bool _closed = false;

  int get port => _server.port;

  /// Full download URL to open or display as a QR code.
  String get url => 'http://$host:${_server.port}/$token';

  /// Starts serving [files] on [host] (or a loopback bind when testing).
  static Future<LinkShareServer> start({
    required List<SendSource> files,
    required String host,
    InternetAddress? bindAddress,
  }) async {
    final tokenBytes = List<int>.generate(
      16,
      (_) => Random.secure().nextInt(256),
    );
    final token = base64Url.encode(tokenBytes).replaceAll('=', '');
    final server = await HttpServer.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      0,
    );
    final instance = LinkShareServer._(server, List.of(files), token, host);
    unawaited(instance._serve());
    return instance;
  }

  Future<void> _serve() async {
    await for (final req in _server) {
      if (_closed) break;
      try {
        await _handle(req);
      } catch (_) {
        try {
          req.response.statusCode = HttpStatus.internalServerError;
          await req.response.close();
        } catch (_) {}
      }
    }
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers.set('X-Content-Type-Options', 'nosniff');
    res.headers.set('Referrer-Policy', 'no-referrer');
    res.headers.set('Cache-Control', 'no-store');

    if (req.method != 'GET' && req.method != 'HEAD') {
      res.statusCode = HttpStatus.methodNotAllowed;
      await res.close();
      return;
    }

    final segments = req.uri.pathSegments;
    if (segments.isEmpty || segments.first != token) {
      res.statusCode = HttpStatus.notFound;
      await res.close();
      return;
    }

    // GET /<token> -> clean browser download page
    if (segments.length == 1 || (segments.length == 2 && segments[1].isEmpty)) {
      res.headers.contentType = ContentType.html;
      res.write(_buildHtmlPage());
      await res.close();
      return;
    }

    // GET /<token>/file/<index> -> stream the staged file
    if (segments.length == 3 && segments[1] == 'file') {
      final index = int.tryParse(segments[2]);
      if (index == null || index < 0 || index >= _files.length) {
        res.statusCode = HttpStatus.notFound;
        await res.close();
        return;
      }
      final source = _files[index];
      final safeName = _sanitizeDownloadName(source.name);
      final asciiName = safeName.replaceAll(RegExp(r'[^\x20-\x7E]'), '_');
      final encodedName = Uri.encodeComponent(safeName);
      res.headers.contentType = ContentType.binary;
      res.headers.contentLength = source.size;
      res.headers.set(
        'Content-Disposition',
        'attachment; filename="$asciiName"; filename*=UTF-8\'\'$encodedName',
      );
      if (req.method == 'HEAD') {
        await res.close();
        return;
      }
      await res.addStream(source.open());
      await res.close();
      return;
    }

    res.statusCode = HttpStatus.notFound;
    await res.close();
  }

  String _buildHtmlPage() {
    final esc = const HtmlEscape(HtmlEscapeMode.element);
    final rows = StringBuffer();
    for (var i = 0; i < _files.length; i++) {
      final f = _files[i];
      rows.writeln(
        '<a class="item" href="/$token/file/$i">'
        '<span class="name">${esc.convert(f.name)}</span>'
        '<span class="meta">${esc.convert(formatBytes(f.size))} · Download</span>'
        '</a>',
      );
    }
    final count = _files.length;
    final total = _files.fold<int>(0, (sum, f) => sum + f.size);
    return '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Isekai Drop</title>
<style>
:root{color-scheme:light dark;--bg:#f2f2f7;--card:#fff;--text:#111;--muted:#636366;--accent:#007aff}
@media(prefers-color-scheme:dark){:root{--bg:#161618;--card:#242427;--text:#f5f5f7;--muted:#98989d;--accent:#0a84ff}}
body{margin:0;padding:24px 16px;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;background:var(--bg);color:var(--text)}
main{max-width:520px;margin:0 auto}
h1{font-size:22px;font-weight:600;margin:0 0 4px}
p{color:var(--muted);font-size:14px;margin:0 0 20px}
.item{display:flex;flex-direction:column;gap:4px;padding:14px 16px;margin-bottom:10px;border-radius:14px;background:var(--card);color:inherit;text-decoration:none}
.name{font-weight:600;word-break:break-word}
.meta{font-size:13px;color:var(--accent)}
</style>
</head>
<body>
<main>
<h1>Isekai Drop</h1>
<p>$count ${count == 1 ? 'file' : 'files'} · ${esc.convert(formatBytes(total))}</p>
$rows
</main>
</body>
</html>''';
  }

  static String _sanitizeDownloadName(String raw) {
    final base = raw.split(RegExp(r'[\\/]')).last;
    final cleaned = base
        .replaceAll(RegExp(r'[\r\n"\x00-\x1F\x7F]'), '_')
        .trim();
    return cleaned.isEmpty ? 'file' : cleaned;
  }

  Future<void> stop() async {
    if (_closed) return;
    _closed = true;
    await _server.close(force: true);
  }
}
