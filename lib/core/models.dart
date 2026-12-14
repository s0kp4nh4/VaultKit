class Entry {
  const Entry({
    required this.id,
    required this.name,
    required this.username,
    required this.password,
    this.website = '',
    this.notes = '',
    this.isFavorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id, name, username, password, website, notes;
  final bool isFavorite;
  final DateTime createdAt, updatedAt;

  Entry copyWith({
    String? name,
    String? username,
    String? password,
    String? website,
    String? notes,
    bool? isFavorite,
    DateTime? updatedAt,
  }) =>
      Entry(
        id: id,
        name: name ?? this.name,
        username: username ?? this.username,
        password: password ?? this.password,
        website: website ?? this.website,
        notes: notes ?? this.notes,
        isFavorite: isFavorite ?? this.isFavorite,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'password': password,
        'website': website,
        'notes': notes,
        'isFavorite': isFavorite,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        name: j['name'] as String,
        username: j['username'] as String,
        password: j['password'] as String,
        website: j['website'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        isFavorite: j['isFavorite'] as bool? ?? false,
        createdAt: DateTime.parse(j['createdAt'] as String),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
      );
}

/// Immutable: every change returns a new Vault.
class Vault {
  Vault([List<Entry> entries = const []])
      : entries = List.unmodifiable(entries);

  final List<Entry> entries;

  Vault add(Entry e) => Vault([...entries, e]);

  Vault update(Entry e) {
    if (!entries.any((x) => x.id == e.id)) {
      throw ArgumentError('Entry not found');
    }
    return Vault([for (final x in entries) x.id == e.id ? e : x]);
  }

  Vault remove(String id) => Vault([
        for (final x in entries)
          if (x.id != id) x
      ]);

  List<Entry> search(String query, {bool favoritesOnly = false}) {
    final q = query.trim().toLowerCase();
    return entries.where((e) {
      if (favoritesOnly && !e.isFavorite) return false;
      return q.isEmpty ||
          e.name.toLowerCase().contains(q) ||
          e.username.toLowerCase().contains(q) ||
          e.website.toLowerCase().contains(q);
    }).toList();
  }

  Map<String, dynamic> toJson() =>
      {'version': 1, 'entries': entries.map((e) => e.toJson()).toList()};

  factory Vault.fromJson(Map<String, dynamic> j) {
    if (j['version'] != 1) throw const FormatException('Unknown version');
    return Vault([
      for (final e in j['entries'] as List)
        Entry.fromJson(e as Map<String, dynamic>)
    ]);
  }
}
