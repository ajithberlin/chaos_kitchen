// Platform-selecting facade for the room host.
export 'host_session_stub.dart' if (dart.library.io) 'host_session_io.dart';
