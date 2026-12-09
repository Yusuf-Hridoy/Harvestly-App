import '../shared/logic/app_clock.dart';

/// What a diary belongs to.
enum DiaryOwnerKind {
  crop,
  group;

  /// The kind saved under this name, or crop when the name is unknown.
  static DiaryOwnerKind fromName(String? name) {
    for (final DiaryOwnerKind kind in DiaryOwnerKind.values) {
      if (kind.name == name) return kind;
    }
    return DiaryOwnerKind.crop;
  }
}

/// The crop or animal group a diary entry was written about.
///
/// A crop also keeps the field it grows in, because a crop id is only
/// unique inside its own field.
class DiaryOwner {
  const DiaryOwner({required this.kind, required this.id, this.fieldId});

  /// A diary on one crop.
  const DiaryOwner.crop({required this.fieldId, required String cropId})
    : kind = DiaryOwnerKind.crop,
      id = cropId;

  /// A diary on one animal group.
  const DiaryOwner.group(String groupId)
    : kind = DiaryOwnerKind.group,
      id = groupId,
      fieldId = null;

  factory DiaryOwner.fromJson(Map<String, dynamic> json) => DiaryOwner(
    kind: DiaryOwnerKind.fromName(json['kind'] as String?),
    id: json['id'] as String,
    fieldId: json['fieldId'] as String?,
  );

  final DiaryOwnerKind kind;

  /// The crop id or the animal group id.
  final String id;

  /// The field a crop grows in. Null for an animal group.
  final String? fieldId;

  bool get isCrop => kind == DiaryOwnerKind.crop;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'kind': kind.name,
    'id': id,
    if (fieldId != null) 'fieldId': fieldId,
  };

  @override
  bool operator ==(Object other) =>
      other is DiaryOwner &&
      other.kind == kind &&
      other.id == id &&
      other.fieldId == fieldId;

  @override
  int get hashCode => Object.hash(kind, id, fieldId);
}

/// Where one photo lives.
///
/// Either a picture that ships with the app, written `asset:samples/x.png`,
/// or one the app saved itself, written `file:x.jpg`. A sample can never go
/// missing, which is why the sample diary entries only use those.
class PhotoRef {
  const PhotoRef(this.value);

  /// One of the four leaf pictures that ship with the app.
  const PhotoRef.sample(String name) : value = 'asset:samples/$name';

  /// A photo the app saved in this account's photo folder.
  const PhotoRef.file(String name) : value = 'file:$name';

  /// The raw text, which is what gets saved.
  final String value;

  bool get isAsset => value.startsWith('asset:');
  bool get isFile => value.startsWith('file:');

  /// The asset path Flutter needs, for example "assets/samples/leaf_spot.png".
  String get assetPath => 'assets/${value.substring('asset:'.length)}';

  /// The file name inside the account's photo folder.
  String get fileName => value.substring('file:'.length);

  @override
  bool operator ==(Object other) => other is PhotoRef && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// What a leaf check decided about one photo.
class LeafCheckRecord {
  const LeafCheckRecord({required this.result, required this.confidence});

  factory LeafCheckRecord.fromJson(Map<String, dynamic> json) =>
      LeafCheckRecord(
        result: json['result'] as String,
        confidence: (json['confidence'] as num).toInt(),
      );

  /// One of healthy, spot, yellow or pests.
  final String result;

  /// How sure it claims to be, as a whole percent.
  final int confidence;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'result': result,
    'confidence': confidence,
  };
}

/// One note in a diary, with up to three photos.
class DiaryEntry {
  const DiaryEntry({
    required this.id,
    required this.owner,
    required this.date,
    this.note = '',
    this.photos = const <PhotoRef>[],
    this.leafCheck,
    required this.createdAt,
  });

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
    id: json['id'] as String,
    owner: DiaryOwner.fromJson(json['owner'] as Map<String, dynamic>),
    date: DateTime.parse(json['date'] as String),
    note: (json['note'] as String?) ?? '',
    photos: <PhotoRef>[
      for (final dynamic photo
          in (json['photos'] as List<dynamic>? ?? const []))
        PhotoRef(photo as String),
    ],
    leafCheck: json['leafCheck'] == null
        ? null
        : LeafCheckRecord.fromJson(json['leafCheck'] as Map<String, dynamic>),
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  /// How many photos one entry may hold.
  static const int maxPhotos = 3;

  /// How long a note may be.
  static const int maxNote = 300;

  final String id;
  final DiaryOwner owner;

  /// The day it is about, with no time of day.
  final DateTime date;

  /// What the user wrote. May be empty when there are photos.
  final String note;

  final List<PhotoRef> photos;

  /// The leaf check this entry came from, when it came from one.
  final LeafCheckRecord? leafCheck;

  /// When the entry was made, which breaks ties between entries on the
  /// same day.
  final DateTime createdAt;

  /// The photos that live in the account's photo folder.
  List<PhotoRef> get filePhotos =>
      photos.where((PhotoRef photo) => photo.isFile).toList();

  DiaryEntry copyWith({
    DateTime? date,
    String? note,
    List<PhotoRef>? photos,
    LeafCheckRecord? leafCheck,
    bool clearLeafCheck = false,
  }) => DiaryEntry(
    id: id,
    owner: owner,
    date: date ?? this.date,
    note: note ?? this.note,
    photos: photos ?? this.photos,
    leafCheck: clearLeafCheck ? null : (leafCheck ?? this.leafCheck),
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'owner': owner.toJson(),
    'date': AppClock.dateOnly(date).toIso8601String(),
    'note': note,
    'photos': <String>[for (final PhotoRef photo in photos) photo.value],
    if (leafCheck != null) 'leafCheck': leafCheck!.toJson(),
    'createdAt': createdAt.toIso8601String(),
  };
}
