import 'package:http/io_client.dart';

import '../config/service_config.dart';
import '../session/session_cookie.dart';
import 'api_transport.dart';
import 'http_transport.dart';

ApiTransport createTransport(ServiceConfig config, SessionCookie cookie) =>
    HttpTransport(config, IOClient(), cookie: cookie, native: true);
