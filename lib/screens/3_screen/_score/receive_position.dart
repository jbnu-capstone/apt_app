import 'package:socket_io_client/socket_io_client.dart' as io;

class ReceivePosition {
  final String serverUrl;
  io.Socket? _socket;
  Function(Map<String, dynamic>)? onPositionReceived;

  ReceivePosition({
    required this.serverUrl,
    this.onPositionReceived,
  }) {
    _initializeSocket();
  }

  void _initializeSocket() {
    _socket = io.io(serverUrl, <String, dynamic>{
      'transports': [
        'websocket'
      ],
      'autoConnect': true,
    });

    _socket?.onConnect((_) {
      print('Socket connected');
    });

    _socket?.onDisconnect((_) {
      print('Socket disconnected');
    });

    _socket?.on('position', (data) {
      print('Received position data: $data');
      if (onPositionReceived != null) {
        onPositionReceived!(data);
      }
    });

    _socket?.onError((error) {
      print('Socket error: $error');
    });
  }

  void dispose() {
    _socket?.disconnect();
    _socket?.dispose();
  }
}
