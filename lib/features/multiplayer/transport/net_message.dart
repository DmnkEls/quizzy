import 'dart:convert';

/// Message types of the network protocol (plan section 7). Every message is
/// one line of JSON: `{"t": type, "d": data}`.
abstract final class NetType {
  // Client → host
  static const String join = 'join';
  static const String sets = 'sets';
  static const String supply = 'supply';
  static const String pickCategory = 'pick_category';
  static const String jokerPick = 'joker_pick';
  static const String answer = 'answer';
  static const String synced = 'synced';
  static const String bye = 'bye';

  // Both directions
  static const String ping = 'ping';

  // Host → client
  static const String welcome = 'welcome';
  static const String lobby = 'lobby';
  static const String need = 'need';
  static const String chooseCategory = 'choose_category';
  static const String waitCategory = 'wait_category';
  static const String round = 'round';
  static const String matchStart = 'match_start';
  static const String verdict = 'verdict';
  static const String progress = 'progress';
  static const String result = 'result';
  static const String error = 'error';
  static const String loading = 'loading';
  static const String waitJoker = 'wait_joker';
  static const String waitResults = 'wait_results';
  static const String roundEnd = 'round_end';
  static const String estimateResult = 'estimate_result';
}

/// One protocol message.
class NetMessage {
  const NetMessage(this.type, [this.data = const {}]);

  /// Parses one decoded JSON object. Throws [FormatException] on bad input.
  factory NetMessage.fromJson(Map<String, dynamic> json) {
    final type = json['t'];
    final data = json['d'];
    if (type is! String) throw const FormatException('Missing message type.');
    if (data != null && data is! Map) {
      throw const FormatException('Message data must be an object.');
    }
    return NetMessage(
      type,
      data == null ? const {} : Map<String, dynamic>.from(data as Map),
    );
  }

  /// Largest line we accept. Protects the app against a broken peer.
  static const int maxLineLength = 2 * 1024 * 1024;

  final String type;
  final Map<String, dynamic> data;

  Map<String, dynamic> toJson() => {'t': type, 'd': data};

  /// The line as sent over the socket, including the terminating newline.
  String encodeLine() => '${jsonEncode(toJson())}\n';

  /// Decodes one line. Returns `null` for anything that is not a valid
  /// message, so a broken line never crashes a match.
  static NetMessage? decodeLine(String line) {
    if (line.isEmpty || line.length > maxLineLength) return null;
    try {
      final json = jsonDecode(line);
      if (json is! Map<String, dynamic>) return null;
      return NetMessage.fromJson(json);
    } on Object {
      return null;
    }
  }

  @override
  String toString() => 'NetMessage($type)';
}
