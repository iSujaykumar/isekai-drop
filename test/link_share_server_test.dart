import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekaidrop/engine/core/send_source.dart';
import 'package:isekaidrop/engine/link_share_server.dart';
import 'package:path/path.dart' as p;

void main() {
  group('LinkShareServer (Share via Link)', () {
    late Directory tmp;
    late LinkShareServer server;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('isekai_link_');
      final f = File(p.join(tmp.path, 'hello world.txt'))
        ..writeAsStringSync('hi from link share');
      server = await LinkShareServer.start(
        files: [FileSendSource(f)],
        host: '127.0.0.1',
        bindAddress: InternetAddress.loopbackIPv4,
      );
    });

    tearDown(() async {
      await server.stop();
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    test('serves HTML listing and streams file with safe headers', () async {
      final client = HttpClient();
      addTearDown(client.close);

      final pageReq = await client.getUrl(Uri.parse(server.url));
      final pageRes = await pageReq.close();
      expect(pageRes.statusCode, HttpStatus.ok);
      final html = await pageRes
          .transform(const SystemEncoding().decoder)
          .join();
      expect(html, contains('hello world.txt'));
      expect(pageRes.headers.value('x-content-type-options'), 'nosniff');

      final dlReq = await client.getUrl(Uri.parse('${server.url}/file/0'));
      final dlRes = await dlReq.close();
      expect(dlRes.statusCode, HttpStatus.ok);
      expect(
        dlRes.headers.value('content-disposition'),
        contains('attachment;'),
      );
      expect(dlRes.headers.value('x-content-type-options'), 'nosniff');
      final body = await dlRes.transform(const SystemEncoding().decoder).join();
      expect(body, 'hi from link share');
    });

    test('rejects wrong token, out-of-range index, and POST', () async {
      final client = HttpClient();
      addTearDown(client.close);

      final badToken = await client.getUrl(
        Uri.parse('http://127.0.0.1:${server.port}/wrongtoken'),
      );
      final badTokenRes = await badToken.close();
      await badTokenRes.drain<void>();
      expect(badTokenRes.statusCode, HttpStatus.notFound);

      final badIdx = await client.getUrl(Uri.parse('${server.url}/file/9'));
      final badIdxRes = await badIdx.close();
      await badIdxRes.drain<void>();
      expect(badIdxRes.statusCode, HttpStatus.notFound);

      final postReq = await client.postUrl(Uri.parse(server.url));
      final postRes = await postReq.close();
      await postRes.drain<void>();
      expect(postRes.statusCode, HttpStatus.methodNotAllowed);
    });
  });
}
