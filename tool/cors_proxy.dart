// ignore_for_file: avoid_print
// Proxy só para desenvolvimento: evita CORS no Flutter Web ao repassar para a API no Render.
//
// Uso (dois terminais):
//   dart run tool/cors_proxy.dart
//   flutter run -d web-server --dart-define=API_BASE_URL=http://127.0.0.1:8787/api
//
// Se a porta 8787 estiver ocupada:
//   dart run tool/cors_proxy.dart --port=8788
//   ... --dart-define=API_BASE_URL=http://127.0.0.1:8788/api

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const String _defaultUpstream = 'https://contabilizei-poc.onrender.com';

void main(List<String> args) async {
  var port = 8787;
  var upstream = _defaultUpstream;
  for (final a in args) {
    if (a.startsWith('--port=')) {
      port = int.tryParse(a.split('=').last) ?? port;
    }
    if (a.startsWith('--upstream=')) {
      upstream = a.split('=').last;
      if (upstream.endsWith('/')) upstream = upstream.substring(0, upstream.length - 1);
    }
  }

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  print('Proxy CORS (dev): http://127.0.0.1:$port');
  print('Encaminhando /api/* -> $upstream/api/*');
  print('');
  print('Flutter Web:');
  print('  flutter run -d web-server --dart-define=API_BASE_URL=http://127.0.0.1:$port/api');
  print('');

  await for (final req in server) {
    unawaited(
      _handle(req, upstream).catchError((Object e, StackTrace st) {
        stderr.writeln('Erro no handler: $e\n$st');
      }),
    );
  }
}

void _cors(HttpResponse res) {
  res.headers.set('Access-Control-Allow-Origin', '*');
  res.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  // Inclui variações que o browser manda no preflight (ex.: content-type em minúsculo).
  res.headers.set(
    'Access-Control-Allow-Headers',
    'Content-Type, Accept, Authorization, X-Requested-With',
  );
}

Future<void> _handle(HttpRequest req, String upstream) async {
  _cors(req.response);

  if (req.method == 'OPTIONS') {
    req.response.statusCode = HttpStatus.noContent;
    await req.response.close();
    return;
  }

  final path = req.uri.path;
  if (path == '/' || path == '') {
    req.response.headers.contentType = ContentType.html;
    req.response.write(
      '<p>Proxy ativo. Use <code>API_BASE_URL=http://127.0.0.1:${req.uri.port}/api</code> no Flutter.</p>',
    );
    await req.response.close();
    return;
  }

  if (path != '/api/query' || req.method != 'POST') {
    req.response.statusCode = HttpStatus.notFound;
    req.response.write(jsonEncode({'error': 'Só POST /api/query é suportado neste proxy de teste.'}));
    await req.response.close();
    return;
  }

  // Repassa o corpo em bytes (sem decode/re-encode) e define Content-Length no upstream.
  // Só com `write(string)` alguns ambientes enviam corpo vazio e a API responde 400
  // ("Field 'question' is required.").
  final bodyBytes = await _readRequestBody(req);
  if (bodyBytes.isEmpty) {
    stderr.writeln('Aviso: POST /api/query com corpo vazio (verifique o client).');
  }

  final client = HttpClient();
  try {
    final uri = Uri.parse('$upstream/api/query');
    final upstreamReq = await client.postUrl(uri);
    final incomingType = req.headers.contentType?.toString();
    upstreamReq.headers.set(
      HttpHeaders.contentTypeHeader,
      incomingType ?? 'application/json; charset=utf-8',
    );
    upstreamReq.contentLength = bodyBytes.length;
    upstreamReq.add(bodyBytes);
    final upstreamRes = await upstreamReq.close();

    req.response.statusCode = upstreamRes.statusCode;
    final ctype = upstreamRes.headers.contentType;
    if (ctype != null) {
      req.response.headers.contentType = ctype;
    } else {
      req.response.headers.contentType = ContentType.json;
    }

    await req.response.addStream(upstreamRes);
    await req.response.close();
  } catch (e, st) {
    stderr.writeln('Erro ao encaminhar: $e\n$st');
    req.response.headers.contentType = ContentType.json;
    req.response.statusCode = HttpStatus.badGateway;
    req.response.write(jsonEncode({'error': e.toString()}));
    await req.response.close();
  } finally {
    client.close(force: true);
  }
}

Future<Uint8List> _readRequestBody(HttpRequest req) async {
  final bb = BytesBuilder(copy: false);
  await for (final chunk in req) {
    bb.add(chunk);
  }
  return bb.takeBytes();
}
