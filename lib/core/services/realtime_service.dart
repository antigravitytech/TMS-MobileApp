import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../network/token_utils.dart';

/// One native connection for a signed-in account. Tokens stay in the header.
class RealtimeService {
  RealtimeService(this.base, this.receive);
  final Uri base;
  final void Function(String, Map<String, dynamic>) receive;
  WebSocket? _socket;
  bool _closed = false;
  Timer? _retry, _heartbeat;
  int _delay = 1;
  final _seen = <String>{};
  final _typing = <String, DateTime>{};
  Future<void> connect() async {
    if (_closed ||
        !{'http', 'https'}.contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      return;
    }
    WebSocket? socket;
    try {
      final token = await TokenUtils().getAccessToken();
      if (token == null || _closed) return;
      final url = base.replace(
        scheme: base.scheme == 'https' ? 'wss' : 'ws',
        path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/ws/',
      );
      socket = await WebSocket.connect(
        url.toString(),
        headers: {HttpHeaders.authorizationHeader: 'Bearer $token'},
      );
      if (_closed) {
        await socket.close();
        return;
      }
      _socket = socket;
      await for (final frame in socket) {
        if (_closed) break;
        if (frame is! String) continue;
        final message = jsonDecode(frame);
        if (message is! Map<String, dynamic>) continue;
        final id = message['event_id'],
            type = message['type'],
            data = message['data'];
        if (id is! String ||
            type is! String ||
            data is! Map<String, dynamic> ||
            !_seen.add(id)) {
          continue;
        }
        if (_seen.length > 512) _seen.remove(_seen.first);
        if (type == 'connection.ready') {
          _delay = 1;
          final seconds = data['heartbeat_seconds'] as int? ?? 25;
          _heartbeat?.cancel();
          _heartbeat = Timer.periodic(
            Duration(seconds: seconds.clamp(1, 120)),
            (_) => _send({'type': 'ping'}),
          );
        }
        receive(type, data);
      }
    } on Object {
      // HTTP polling remains available while the socket reconnects.
    } finally {
      _heartbeat?.cancel();
      _socket = null;
      await socket?.close();
      if (!_closed && !{4401, 4403, 4429, 1008}.contains(socket?.closeCode)) {
        _retry = Timer(Duration(seconds: _delay), connect);
        _delay = (_delay * 2).clamp(1, 30);
      }
    }
  }

  void _send(Map<String, dynamic> data) {
    final socket = _socket;
    if (socket?.readyState == WebSocket.open) socket!.add(jsonEncode(data));
  }

  void typing(String id, bool active) {
    final now = DateTime.now();
    final previous = _typing[id];
    if (active &&
        previous != null &&
        now.difference(previous) < const Duration(seconds: 3)) {
      return;
    }
    if (!active && previous == null) return;
    if (active) {
      _typing[id] = now;
    } else {
      _typing.remove(id);
    }
    _send({
      'type': active ? 'typing.start' : 'typing.stop',
      'conversation_id': id,
    });
  }

  void dispose() {
    _closed = true;
    _retry?.cancel();
    _heartbeat?.cancel();
    _socket?.close();
  }
}
