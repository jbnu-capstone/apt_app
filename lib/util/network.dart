import 'package:apt/_constants.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class NetworkUtil {
  late final String _serverUrl;

  NetworkUtil() {
    _serverUrl = "${dotenv.get(KEY_SERVER_URL)}/";
  }

  WebSocketChannel getChannel(String channelName) {
    final Uri uri = Uri.parse("$_serverUrl$channelName");
    return WebSocketChannel.connect(uri);
  }
}

late final NetworkUtil networkUtil;
