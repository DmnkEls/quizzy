import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// Creates a new random id (UUID v4).
String newId() => _uuid.v4();
