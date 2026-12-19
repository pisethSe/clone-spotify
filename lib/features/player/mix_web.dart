import 'dart:js_interop';
import 'dart:convert';

@JS('SidewaveMixer')
extension type _Deck._(JSObject _) implements JSObject {
  external _Deck();
  external JSPromise<JSString> command(JSString method, JSString encoded);
}

class AudioDeck {
  _Deck? _deck;
  Future<dynamic> send(
    String method, [
    Map<String, dynamic> args = const {},
  ]) async {
    if (_deck == null && method != 'load') return null;
    final deck = _deck ??= _Deck();
    if (method == 'close') _deck = null;
    final response = await deck
        .command(method.toJS, jsonEncode(args).toJS)
        .toDart;
    return jsonDecode(response.toDart);
  }
}
