// Platform-selecting facade for the room guest.
export 'client_session_stub.dart' if (dart.library.io) 'client_session_io.dart';
