class BookCategories {
  static const String all = 'Tất cả';
  static const String uncategorized = 'Tài liệu';

  static const List<String> defaults = [
    'Tài liệu',
    'Kinh doanh',
    'Công nghệ',
    'Tâm lý & Kỹ năng',
    'Văn học',
    'Học ngoại ngữ',
    'Báo & Web',
  ];

  static String defaultForSource(String sourceTypeName) {
    if (sourceTypeName == 'web') return 'Báo & Web';
    if (sourceTypeName == 'epub') return 'Văn học';
    return uncategorized;
  }
}

class BookCollection {
  final String id;
  final String name;
  final String description;
  final String iconName;
  final int colorArgb;
  final DateTime createdAt;
  final int bookCount;

  const BookCollection({
    required this.id,
    required this.name,
    this.description = '',
    this.iconName = 'folder',
    this.colorArgb = 0xFF1565C0,
    required this.createdAt,
    this.bookCount = 0,
  });

  BookCollection copyWith({
    String? name,
    String? description,
    String? iconName,
    int? colorArgb,
    int? bookCount,
  }) {
    return BookCollection(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      iconName: iconName ?? this.iconName,
      colorArgb: colorArgb ?? this.colorArgb,
      createdAt: createdAt,
      bookCount: bookCount ?? this.bookCount,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'icon_name': iconName,
      'color_argb': colorArgb,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory BookCollection.fromMap(Map<String, Object?> map) {
    return BookCollection(
      id: map['id'] as String,
      name: map['name'] as String,
      description: (map['description'] as String?) ?? '',
      iconName: (map['icon_name'] as String?) ?? 'folder',
      colorArgb: (map['color_argb'] as int?) ?? 0xFF1565C0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      bookCount: (map['book_count'] as int?) ?? 0,
    );
  }
}
