import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';

class PosSocketEvent {
  const PosSocketEvent({required this.name, this.payload});

  final String name;
  final dynamic payload;
}

class SocketService {
  io.Socket? _socket;
  int? _activeVendorId;

  final _connectedCtrl = StreamController<bool>.broadcast();
  final _eventCtrl = StreamController<PosSocketEvent>.broadcast();

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Stream<bool> get connectionStream => _connectedCtrl.stream;
  Stream<PosSocketEvent> get eventStream => _eventCtrl.stream;

  void connectForVendor(int vendorId) {
    if (_activeVendorId == vendorId && _socket != null) {
      if (!_socket!.connected) _socket!.connect();
      return;
    }
    disconnect();
    _activeVendorId = vendorId;

    final socket = io.io(
      AppConfig.apiBaseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableAutoConnect()
          .enableReconnection()
          .setReconnectionDelay(2000)
          .setReconnectionDelayMax(10000)
          .build(),
    );

    socket.onConnect((_) {
      _setConnected(true);
      if (_activeVendorId != null) {
        socket.emit('join:vendor', _activeVendorId);
      }
    });

    socket.onReconnect((_) {
      _setConnected(true);
      if (_activeVendorId != null) {
        socket.emit('join:vendor', _activeVendorId);
      }
    });

    socket.onDisconnect((_) => _setConnected(false));
    socket.onConnectError((_) => _setConnected(false));
    socket.onError((_) => _setConnected(false));

    for (final evt in const ['order:new', 'order:updated', 'inventory:updated']) {
      socket.on(evt, (data) {
        _eventCtrl.add(PosSocketEvent(name: evt, payload: data));
      });
    }

    _socket = socket;
  }

  void _setConnected(bool next) {
    if (_isConnected != next) {
      _isConnected = next;
      if (!_connectedCtrl.isClosed) {
        _connectedCtrl.add(next);
      }
    }
  }

  void disconnect() {
    _activeVendorId = null;
    _socket?.dispose();
    _socket = null;
    _setConnected(false);
  }

  void dispose() {
    disconnect();
    _connectedCtrl.close();
    _eventCtrl.close();
  }
}

final socketServiceProvider = Provider<SocketService>((ref) {
  final svc = SocketService();
  ref.onDispose(svc.dispose);
  return svc;
});

final socketConnectedProvider = StreamProvider<bool>((ref) async* {
  final svc = ref.watch(socketServiceProvider);
  yield svc.isConnected;
  yield* svc.connectionStream;
});
