/// A player in a match.
class Player {
  const Player({required this.id, required this.name});

  factory Player.fromJson(Map<String, dynamic> json) =>
      Player(id: json['id'] as String, name: json['name'] as String);

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  Player copyWith({String? id, String? name}) =>
      Player(id: id ?? this.id, name: name ?? this.name);

  @override
  bool operator ==(Object other) =>
      other is Player && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}
