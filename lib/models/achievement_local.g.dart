// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'achievement_local.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetAchievementRecordCollection on Isar {
  IsarCollection<AchievementRecord> get achievementRecords => this.collection();
}

const AchievementRecordSchema = CollectionSchema(
  name: r'AchievementRecord',
  id: -1070024795934703256,
  properties: {
    r'completedPhases': PropertySchema(
      id: 0,
      name: r'completedPhases',
      type: IsarType.long,
    ),
    r'currentValue': PropertySchema(
      id: 1,
      name: r'currentValue',
      type: IsarType.double,
    ),
    r'dirty': PropertySchema(
      id: 2,
      name: r'dirty',
      type: IsarType.bool,
    ),
    r'id': PropertySchema(
      id: 3,
      name: r'id',
      type: IsarType.string,
    ),
    r'lastSyncedAt': PropertySchema(
      id: 4,
      name: r'lastSyncedAt',
      type: IsarType.dateTime,
    ),
    r'notifiedAt': PropertySchema(
      id: 5,
      name: r'notifiedAt',
      type: IsarType.dateTime,
    ),
    r'phaseNotifiedAtMs': PropertySchema(
      id: 6,
      name: r'phaseNotifiedAtMs',
      type: IsarType.longList,
    ),
    r'phaseUnlockedAtMs': PropertySchema(
      id: 7,
      name: r'phaseUnlockedAtMs',
      type: IsarType.longList,
    ),
    r'pinned': PropertySchema(
      id: 8,
      name: r'pinned',
      type: IsarType.bool,
    ),
    r'pinnedOrder': PropertySchema(
      id: 9,
      name: r'pinnedOrder',
      type: IsarType.long,
    ),
    r'unlockedAt': PropertySchema(
      id: 10,
      name: r'unlockedAt',
      type: IsarType.dateTime,
    ),
    r'updatedAt': PropertySchema(
      id: 11,
      name: r'updatedAt',
      type: IsarType.dateTime,
    )
  },
  estimateSize: _achievementRecordEstimateSize,
  serialize: _achievementRecordSerialize,
  deserialize: _achievementRecordDeserialize,
  deserializeProp: _achievementRecordDeserializeProp,
  idName: r'isarId',
  indexes: {
    r'id': IndexSchema(
      id: -3268401673993471357,
      name: r'id',
      unique: true,
      replace: true,
      properties: [
        IndexPropertySchema(
          name: r'id',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'dirty': IndexSchema(
      id: 624608328996418504,
      name: r'dirty',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'dirty',
          type: IndexType.value,
          caseSensitive: false,
        )
      ],
    ),
    r'updatedAt': IndexSchema(
      id: -6238191080293565125,
      name: r'updatedAt',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'updatedAt',
          type: IndexType.value,
          caseSensitive: false,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _achievementRecordGetId,
  getLinks: _achievementRecordGetLinks,
  attach: _achievementRecordAttach,
  version: '3.1.0+1',
);

int _achievementRecordEstimateSize(
  AchievementRecord object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.id.length * 3;
  bytesCount += 3 + object.phaseNotifiedAtMs.length * 8;
  bytesCount += 3 + object.phaseUnlockedAtMs.length * 8;
  return bytesCount;
}

void _achievementRecordSerialize(
  AchievementRecord object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.completedPhases);
  writer.writeDouble(offsets[1], object.currentValue);
  writer.writeBool(offsets[2], object.dirty);
  writer.writeString(offsets[3], object.id);
  writer.writeDateTime(offsets[4], object.lastSyncedAt);
  writer.writeDateTime(offsets[5], object.notifiedAt);
  writer.writeLongList(offsets[6], object.phaseNotifiedAtMs);
  writer.writeLongList(offsets[7], object.phaseUnlockedAtMs);
  writer.writeBool(offsets[8], object.pinned);
  writer.writeLong(offsets[9], object.pinnedOrder);
  writer.writeDateTime(offsets[10], object.unlockedAt);
  writer.writeDateTime(offsets[11], object.updatedAt);
}

AchievementRecord _achievementRecordDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = AchievementRecord(
    completedPhases: reader.readLongOrNull(offsets[0]) ?? 0,
    currentValue: reader.readDoubleOrNull(offsets[1]) ?? 0,
    dirty: reader.readBoolOrNull(offsets[2]) ?? true,
    id: reader.readString(offsets[3]),
    isarId: id,
    lastSyncedAt: reader.readDateTimeOrNull(offsets[4]),
    notifiedAt: reader.readDateTimeOrNull(offsets[5]),
    phaseNotifiedAtMs: reader.readLongList(offsets[6]) ?? const [],
    phaseUnlockedAtMs: reader.readLongList(offsets[7]) ?? const [],
    pinned: reader.readBoolOrNull(offsets[8]) ?? false,
    pinnedOrder: reader.readLongOrNull(offsets[9]) ?? 0,
    unlockedAt: reader.readDateTimeOrNull(offsets[10]),
    updatedAt: reader.readDateTime(offsets[11]),
  );
  return object;
}

P _achievementRecordDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 1:
      return (reader.readDoubleOrNull(offset) ?? 0) as P;
    case 2:
      return (reader.readBoolOrNull(offset) ?? true) as P;
    case 3:
      return (reader.readString(offset)) as P;
    case 4:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 5:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 6:
      return (reader.readLongList(offset) ?? const []) as P;
    case 7:
      return (reader.readLongList(offset) ?? const []) as P;
    case 8:
      return (reader.readBoolOrNull(offset) ?? false) as P;
    case 9:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 10:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 11:
      return (reader.readDateTime(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _achievementRecordGetId(AchievementRecord object) {
  return object.isarId;
}

List<IsarLinkBase<dynamic>> _achievementRecordGetLinks(
    AchievementRecord object) {
  return [];
}

void _achievementRecordAttach(
    IsarCollection<dynamic> col, Id id, AchievementRecord object) {
  object.isarId = id;
}

extension AchievementRecordByIndex on IsarCollection<AchievementRecord> {
  Future<AchievementRecord?> getById(String id) {
    return getByIndex(r'id', [id]);
  }

  AchievementRecord? getByIdSync(String id) {
    return getByIndexSync(r'id', [id]);
  }

  Future<bool> deleteById(String id) {
    return deleteByIndex(r'id', [id]);
  }

  bool deleteByIdSync(String id) {
    return deleteByIndexSync(r'id', [id]);
  }

  Future<List<AchievementRecord?>> getAllById(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return getAllByIndex(r'id', values);
  }

  List<AchievementRecord?> getAllByIdSync(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'id', values);
  }

  Future<int> deleteAllById(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'id', values);
  }

  int deleteAllByIdSync(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'id', values);
  }

  Future<Id> putById(AchievementRecord object) {
    return putByIndex(r'id', object);
  }

  Id putByIdSync(AchievementRecord object, {bool saveLinks = true}) {
    return putByIndexSync(r'id', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllById(List<AchievementRecord> objects) {
    return putAllByIndex(r'id', objects);
  }

  List<Id> putAllByIdSync(List<AchievementRecord> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'id', objects, saveLinks: saveLinks);
  }
}

extension AchievementRecordQueryWhereSort
    on QueryBuilder<AchievementRecord, AchievementRecord, QWhere> {
  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhere> anyIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhere> anyDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'dirty'),
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhere>
      anyUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'updatedAt'),
      );
    });
  }
}

extension AchievementRecordQueryWhere
    on QueryBuilder<AchievementRecord, AchievementRecord, QWhereClause> {
  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      isarIdEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: isarId,
        upper: isarId,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      isarIdNotEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      isarIdGreaterThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: isarId, includeLower: include),
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      isarIdLessThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: isarId, includeUpper: include),
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      isarIdBetween(
    Id lowerIsarId,
    Id upperIsarId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerIsarId,
        includeLower: includeLower,
        upper: upperIsarId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      idEqualTo(String id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'id',
        value: [id],
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      idNotEqualTo(String id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [],
              upper: [id],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [id],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [id],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [],
              upper: [id],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      dirtyEqualTo(bool dirty) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'dirty',
        value: [dirty],
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      dirtyNotEqualTo(bool dirty) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [],
              upper: [dirty],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [dirty],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [dirty],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [],
              upper: [dirty],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      updatedAtEqualTo(DateTime updatedAt) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'updatedAt',
        value: [updatedAt],
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      updatedAtNotEqualTo(DateTime updatedAt) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'updatedAt',
              lower: [],
              upper: [updatedAt],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'updatedAt',
              lower: [updatedAt],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'updatedAt',
              lower: [updatedAt],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'updatedAt',
              lower: [],
              upper: [updatedAt],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      updatedAtGreaterThan(
    DateTime updatedAt, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'updatedAt',
        lower: [updatedAt],
        includeLower: include,
        upper: [],
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      updatedAtLessThan(
    DateTime updatedAt, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'updatedAt',
        lower: [],
        upper: [updatedAt],
        includeUpper: include,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterWhereClause>
      updatedAtBetween(
    DateTime lowerUpdatedAt,
    DateTime upperUpdatedAt, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.between(
        indexName: r'updatedAt',
        lower: [lowerUpdatedAt],
        includeLower: includeLower,
        upper: [upperUpdatedAt],
        includeUpper: includeUpper,
      ));
    });
  }
}

extension AchievementRecordQueryFilter
    on QueryBuilder<AchievementRecord, AchievementRecord, QFilterCondition> {
  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      completedPhasesEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'completedPhases',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      completedPhasesGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'completedPhases',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      completedPhasesLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'completedPhases',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      completedPhasesBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'completedPhases',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      currentValueEqualTo(
    double value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'currentValue',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      currentValueGreaterThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'currentValue',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      currentValueLessThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'currentValue',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      currentValueBetween(
    double lower,
    double upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'currentValue',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      dirtyEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'dirty',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'id',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: '',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      idIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'id',
        value: '',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      isarIdEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      isarIdGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      isarIdLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      isarIdBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'isarId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      lastSyncedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'lastSyncedAt',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      lastSyncedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'lastSyncedAt',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      lastSyncedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'lastSyncedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      lastSyncedAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'lastSyncedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      lastSyncedAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'lastSyncedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      lastSyncedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'lastSyncedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      notifiedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'notifiedAt',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      notifiedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'notifiedAt',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      notifiedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'notifiedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      notifiedAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'notifiedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      notifiedAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'notifiedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      notifiedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'notifiedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsElementEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'phaseNotifiedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsElementGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'phaseNotifiedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsElementLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'phaseNotifiedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsElementBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'phaseNotifiedAtMs',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseNotifiedAtMs',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseNotifiedAtMs',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseNotifiedAtMs',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseNotifiedAtMs',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseNotifiedAtMs',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseNotifiedAtMsLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseNotifiedAtMs',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsElementEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'phaseUnlockedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsElementGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'phaseUnlockedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsElementLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'phaseUnlockedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsElementBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'phaseUnlockedAtMs',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseUnlockedAtMs',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseUnlockedAtMs',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseUnlockedAtMs',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseUnlockedAtMs',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseUnlockedAtMs',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      phaseUnlockedAtMsLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'phaseUnlockedAtMs',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      pinnedEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'pinned',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      pinnedOrderEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'pinnedOrder',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      pinnedOrderGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'pinnedOrder',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      pinnedOrderLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'pinnedOrder',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      pinnedOrderBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'pinnedOrder',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      unlockedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'unlockedAt',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      unlockedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'unlockedAt',
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      unlockedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'unlockedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      unlockedAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'unlockedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      unlockedAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'unlockedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      unlockedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'unlockedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      updatedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'updatedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      updatedAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'updatedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      updatedAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'updatedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterFilterCondition>
      updatedAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'updatedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }
}

extension AchievementRecordQueryObject
    on QueryBuilder<AchievementRecord, AchievementRecord, QFilterCondition> {}

extension AchievementRecordQueryLinks
    on QueryBuilder<AchievementRecord, AchievementRecord, QFilterCondition> {}

extension AchievementRecordQuerySortBy
    on QueryBuilder<AchievementRecord, AchievementRecord, QSortBy> {
  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByCompletedPhases() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedPhases', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByCompletedPhasesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedPhases', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByCurrentValue() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentValue', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByCurrentValueDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentValue', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByDirtyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy> sortById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByLastSyncedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastSyncedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByLastSyncedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastSyncedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByNotifiedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notifiedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByNotifiedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notifiedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByPinned() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinned', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByPinnedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinned', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByPinnedOrder() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinnedOrder', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByPinnedOrderDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinnedOrder', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByUnlockedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'unlockedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByUnlockedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'unlockedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      sortByUpdatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.desc);
    });
  }
}

extension AchievementRecordQuerySortThenBy
    on QueryBuilder<AchievementRecord, AchievementRecord, QSortThenBy> {
  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByCompletedPhases() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedPhases', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByCompletedPhasesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedPhases', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByCurrentValue() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentValue', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByCurrentValueDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'currentValue', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByDirtyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByIsarIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByLastSyncedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastSyncedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByLastSyncedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastSyncedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByNotifiedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notifiedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByNotifiedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'notifiedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByPinned() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinned', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByPinnedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinned', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByPinnedOrder() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinnedOrder', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByPinnedOrderDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pinnedOrder', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByUnlockedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'unlockedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByUnlockedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'unlockedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QAfterSortBy>
      thenByUpdatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.desc);
    });
  }
}

extension AchievementRecordQueryWhereDistinct
    on QueryBuilder<AchievementRecord, AchievementRecord, QDistinct> {
  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByCompletedPhases() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'completedPhases');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByCurrentValue() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'currentValue');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'dirty');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct> distinctById(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'id', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByLastSyncedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'lastSyncedAt');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByNotifiedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'notifiedAt');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByPhaseNotifiedAtMs() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'phaseNotifiedAtMs');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByPhaseUnlockedAtMs() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'phaseUnlockedAtMs');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByPinned() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pinned');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByPinnedOrder() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pinnedOrder');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByUnlockedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'unlockedAt');
    });
  }

  QueryBuilder<AchievementRecord, AchievementRecord, QDistinct>
      distinctByUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'updatedAt');
    });
  }
}

extension AchievementRecordQueryProperty
    on QueryBuilder<AchievementRecord, AchievementRecord, QQueryProperty> {
  QueryBuilder<AchievementRecord, int, QQueryOperations> isarIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isarId');
    });
  }

  QueryBuilder<AchievementRecord, int, QQueryOperations>
      completedPhasesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'completedPhases');
    });
  }

  QueryBuilder<AchievementRecord, double, QQueryOperations>
      currentValueProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'currentValue');
    });
  }

  QueryBuilder<AchievementRecord, bool, QQueryOperations> dirtyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'dirty');
    });
  }

  QueryBuilder<AchievementRecord, String, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<AchievementRecord, DateTime?, QQueryOperations>
      lastSyncedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lastSyncedAt');
    });
  }

  QueryBuilder<AchievementRecord, DateTime?, QQueryOperations>
      notifiedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'notifiedAt');
    });
  }

  QueryBuilder<AchievementRecord, List<int>, QQueryOperations>
      phaseNotifiedAtMsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'phaseNotifiedAtMs');
    });
  }

  QueryBuilder<AchievementRecord, List<int>, QQueryOperations>
      phaseUnlockedAtMsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'phaseUnlockedAtMs');
    });
  }

  QueryBuilder<AchievementRecord, bool, QQueryOperations> pinnedProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pinned');
    });
  }

  QueryBuilder<AchievementRecord, int, QQueryOperations> pinnedOrderProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pinnedOrder');
    });
  }

  QueryBuilder<AchievementRecord, DateTime?, QQueryOperations>
      unlockedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'unlockedAt');
    });
  }

  QueryBuilder<AchievementRecord, DateTime, QQueryOperations>
      updatedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'updatedAt');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetReadingSessionLocalCollection on Isar {
  IsarCollection<ReadingSessionLocal> get readingSessionLocals =>
      this.collection();
}

const ReadingSessionLocalSchema = CollectionSchema(
  name: r'ReadingSessionLocal',
  id: -4030022030794685290,
  properties: {
    r'activeSeconds': PropertySchema(
      id: 0,
      name: r'activeSeconds',
      type: IsarType.long,
    ),
    r'completedBook': PropertySchema(
      id: 1,
      name: r'completedBook',
      type: IsarType.bool,
    ),
    r'endedAt': PropertySchema(
      id: 2,
      name: r'endedAt',
      type: IsarType.dateTime,
    ),
    r'format': PropertySchema(
      id: 3,
      name: r'format',
      type: IsarType.string,
    ),
    r'id': PropertySchema(
      id: 4,
      name: r'id',
      type: IsarType.string,
    ),
    r'itemId': PropertySchema(
      id: 5,
      name: r'itemId',
      type: IsarType.string,
    ),
    r'lastHeartbeatAt': PropertySchema(
      id: 6,
      name: r'lastHeartbeatAt',
      type: IsarType.dateTime,
    ),
    r'maxContinuousSeconds': PropertySchema(
      id: 7,
      name: r'maxContinuousSeconds',
      type: IsarType.long,
    ),
    r'pagesRead': PropertySchema(
      id: 8,
      name: r'pagesRead',
      type: IsarType.double,
    ),
    r'startedAt': PropertySchema(
      id: 9,
      name: r'startedAt',
      type: IsarType.dateTime,
    ),
    r'title': PropertySchema(
      id: 10,
      name: r'title',
      type: IsarType.string,
    )
  },
  estimateSize: _readingSessionLocalEstimateSize,
  serialize: _readingSessionLocalSerialize,
  deserialize: _readingSessionLocalDeserialize,
  deserializeProp: _readingSessionLocalDeserializeProp,
  idName: r'isarId',
  indexes: {
    r'id': IndexSchema(
      id: -3268401673993471357,
      name: r'id',
      unique: true,
      replace: true,
      properties: [
        IndexPropertySchema(
          name: r'id',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'itemId': IndexSchema(
      id: -5342806140158601489,
      name: r'itemId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'itemId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _readingSessionLocalGetId,
  getLinks: _readingSessionLocalGetLinks,
  attach: _readingSessionLocalAttach,
  version: '3.1.0+1',
);

int _readingSessionLocalEstimateSize(
  ReadingSessionLocal object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.format.length * 3;
  bytesCount += 3 + object.id.length * 3;
  bytesCount += 3 + object.itemId.length * 3;
  bytesCount += 3 + object.title.length * 3;
  return bytesCount;
}

void _readingSessionLocalSerialize(
  ReadingSessionLocal object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.activeSeconds);
  writer.writeBool(offsets[1], object.completedBook);
  writer.writeDateTime(offsets[2], object.endedAt);
  writer.writeString(offsets[3], object.format);
  writer.writeString(offsets[4], object.id);
  writer.writeString(offsets[5], object.itemId);
  writer.writeDateTime(offsets[6], object.lastHeartbeatAt);
  writer.writeLong(offsets[7], object.maxContinuousSeconds);
  writer.writeDouble(offsets[8], object.pagesRead);
  writer.writeDateTime(offsets[9], object.startedAt);
  writer.writeString(offsets[10], object.title);
}

ReadingSessionLocal _readingSessionLocalDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = ReadingSessionLocal(
    activeSeconds: reader.readLongOrNull(offsets[0]) ?? 0,
    completedBook: reader.readBoolOrNull(offsets[1]) ?? false,
    endedAt: reader.readDateTimeOrNull(offsets[2]),
    format: reader.readStringOrNull(offsets[3]) ?? '',
    id: reader.readString(offsets[4]),
    isarId: id,
    itemId: reader.readString(offsets[5]),
    lastHeartbeatAt: reader.readDateTime(offsets[6]),
    maxContinuousSeconds: reader.readLongOrNull(offsets[7]) ?? 0,
    pagesRead: reader.readDoubleOrNull(offsets[8]) ?? 0,
    startedAt: reader.readDateTime(offsets[9]),
    title: reader.readStringOrNull(offsets[10]) ?? '',
  );
  return object;
}

P _readingSessionLocalDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 1:
      return (reader.readBoolOrNull(offset) ?? false) as P;
    case 2:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 3:
      return (reader.readStringOrNull(offset) ?? '') as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readString(offset)) as P;
    case 6:
      return (reader.readDateTime(offset)) as P;
    case 7:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 8:
      return (reader.readDoubleOrNull(offset) ?? 0) as P;
    case 9:
      return (reader.readDateTime(offset)) as P;
    case 10:
      return (reader.readStringOrNull(offset) ?? '') as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _readingSessionLocalGetId(ReadingSessionLocal object) {
  return object.isarId;
}

List<IsarLinkBase<dynamic>> _readingSessionLocalGetLinks(
    ReadingSessionLocal object) {
  return [];
}

void _readingSessionLocalAttach(
    IsarCollection<dynamic> col, Id id, ReadingSessionLocal object) {
  object.isarId = id;
}

extension ReadingSessionLocalByIndex on IsarCollection<ReadingSessionLocal> {
  Future<ReadingSessionLocal?> getById(String id) {
    return getByIndex(r'id', [id]);
  }

  ReadingSessionLocal? getByIdSync(String id) {
    return getByIndexSync(r'id', [id]);
  }

  Future<bool> deleteById(String id) {
    return deleteByIndex(r'id', [id]);
  }

  bool deleteByIdSync(String id) {
    return deleteByIndexSync(r'id', [id]);
  }

  Future<List<ReadingSessionLocal?>> getAllById(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return getAllByIndex(r'id', values);
  }

  List<ReadingSessionLocal?> getAllByIdSync(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'id', values);
  }

  Future<int> deleteAllById(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'id', values);
  }

  int deleteAllByIdSync(List<String> idValues) {
    final values = idValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'id', values);
  }

  Future<Id> putById(ReadingSessionLocal object) {
    return putByIndex(r'id', object);
  }

  Id putByIdSync(ReadingSessionLocal object, {bool saveLinks = true}) {
    return putByIndexSync(r'id', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllById(List<ReadingSessionLocal> objects) {
    return putAllByIndex(r'id', objects);
  }

  List<Id> putAllByIdSync(List<ReadingSessionLocal> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'id', objects, saveLinks: saveLinks);
  }
}

extension ReadingSessionLocalQueryWhereSort
    on QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QWhere> {
  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhere>
      anyIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension ReadingSessionLocalQueryWhere
    on QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QWhereClause> {
  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      isarIdEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: isarId,
        upper: isarId,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      isarIdNotEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      isarIdGreaterThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: isarId, includeLower: include),
      );
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      isarIdLessThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: isarId, includeUpper: include),
      );
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      isarIdBetween(
    Id lowerIsarId,
    Id upperIsarId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerIsarId,
        includeLower: includeLower,
        upper: upperIsarId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      idEqualTo(String id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'id',
        value: [id],
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      idNotEqualTo(String id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [],
              upper: [id],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [id],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [id],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'id',
              lower: [],
              upper: [id],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      itemIdEqualTo(String itemId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'itemId',
        value: [itemId],
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterWhereClause>
      itemIdNotEqualTo(String itemId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [],
              upper: [itemId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [itemId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [itemId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [],
              upper: [itemId],
              includeUpper: false,
            ));
      }
    });
  }
}

extension ReadingSessionLocalQueryFilter on QueryBuilder<ReadingSessionLocal,
    ReadingSessionLocal, QFilterCondition> {
  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      activeSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'activeSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      activeSecondsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'activeSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      activeSecondsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'activeSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      activeSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'activeSeconds',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      completedBookEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'completedBook',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      endedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'endedAt',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      endedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'endedAt',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      endedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'endedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      endedAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'endedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      endedAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'endedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      endedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'endedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'format',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'format',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'format',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'format',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'format',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'format',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'format',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'format',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'format',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      formatIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'format',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'id',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'id',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      idIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'id',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      isarIdEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      isarIdGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      isarIdLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      isarIdBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'isarId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'itemId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'itemId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'itemId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      itemIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'itemId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      lastHeartbeatAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'lastHeartbeatAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      lastHeartbeatAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'lastHeartbeatAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      lastHeartbeatAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'lastHeartbeatAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      lastHeartbeatAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'lastHeartbeatAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      maxContinuousSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'maxContinuousSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      maxContinuousSecondsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'maxContinuousSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      maxContinuousSecondsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'maxContinuousSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      maxContinuousSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'maxContinuousSeconds',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      pagesReadEqualTo(
    double value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'pagesRead',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      pagesReadGreaterThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'pagesRead',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      pagesReadLessThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'pagesRead',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      pagesReadBetween(
    double lower,
    double upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'pagesRead',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      startedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'startedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      startedAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'startedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      startedAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'startedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      startedAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'startedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'title',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'title',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'title',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterFilterCondition>
      titleIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'title',
        value: '',
      ));
    });
  }
}

extension ReadingSessionLocalQueryObject on QueryBuilder<ReadingSessionLocal,
    ReadingSessionLocal, QFilterCondition> {}

extension ReadingSessionLocalQueryLinks on QueryBuilder<ReadingSessionLocal,
    ReadingSessionLocal, QFilterCondition> {}

extension ReadingSessionLocalQuerySortBy
    on QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QSortBy> {
  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByActiveSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByActiveSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByCompletedBook() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedBook', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByCompletedBookDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedBook', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByEndedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByEndedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByFormat() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'format', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByFormatDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'format', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByItemId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByItemIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByLastHeartbeatAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHeartbeatAt', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByLastHeartbeatAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHeartbeatAt', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByMaxContinuousSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxContinuousSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByMaxContinuousSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxContinuousSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByPagesRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByPagesReadDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByTitle() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      sortByTitleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.desc);
    });
  }
}

extension ReadingSessionLocalQuerySortThenBy
    on QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QSortThenBy> {
  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByActiveSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByActiveSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByCompletedBook() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedBook', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByCompletedBookDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'completedBook', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByEndedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByEndedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'endedAt', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByFormat() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'format', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByFormatDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'format', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByIsarIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByItemId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByItemIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByLastHeartbeatAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHeartbeatAt', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByLastHeartbeatAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastHeartbeatAt', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByMaxContinuousSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxContinuousSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByMaxContinuousSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxContinuousSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByPagesRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByPagesReadDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedAt', Sort.desc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByTitle() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.asc);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QAfterSortBy>
      thenByTitleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.desc);
    });
  }
}

extension ReadingSessionLocalQueryWhereDistinct
    on QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct> {
  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByActiveSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'activeSeconds');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByCompletedBook() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'completedBook');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByEndedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'endedAt');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByFormat({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'format', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctById({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'id', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByItemId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'itemId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByLastHeartbeatAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'lastHeartbeatAt');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByMaxContinuousSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'maxContinuousSeconds');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByPagesRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pagesRead');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'startedAt');
    });
  }

  QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QDistinct>
      distinctByTitle({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'title', caseSensitive: caseSensitive);
    });
  }
}

extension ReadingSessionLocalQueryProperty
    on QueryBuilder<ReadingSessionLocal, ReadingSessionLocal, QQueryProperty> {
  QueryBuilder<ReadingSessionLocal, int, QQueryOperations> isarIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isarId');
    });
  }

  QueryBuilder<ReadingSessionLocal, int, QQueryOperations>
      activeSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'activeSeconds');
    });
  }

  QueryBuilder<ReadingSessionLocal, bool, QQueryOperations>
      completedBookProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'completedBook');
    });
  }

  QueryBuilder<ReadingSessionLocal, DateTime?, QQueryOperations>
      endedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'endedAt');
    });
  }

  QueryBuilder<ReadingSessionLocal, String, QQueryOperations> formatProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'format');
    });
  }

  QueryBuilder<ReadingSessionLocal, String, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<ReadingSessionLocal, String, QQueryOperations> itemIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'itemId');
    });
  }

  QueryBuilder<ReadingSessionLocal, DateTime, QQueryOperations>
      lastHeartbeatAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lastHeartbeatAt');
    });
  }

  QueryBuilder<ReadingSessionLocal, int, QQueryOperations>
      maxContinuousSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'maxContinuousSeconds');
    });
  }

  QueryBuilder<ReadingSessionLocal, double, QQueryOperations>
      pagesReadProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pagesRead');
    });
  }

  QueryBuilder<ReadingSessionLocal, DateTime, QQueryOperations>
      startedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'startedAt');
    });
  }

  QueryBuilder<ReadingSessionLocal, String, QQueryOperations> titleProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'title');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetReadingDailyStatsCollection on Isar {
  IsarCollection<ReadingDailyStats> get readingDailyStats => this.collection();
}

const ReadingDailyStatsSchema = CollectionSchema(
  name: r'ReadingDailyStats',
  id: -419589601551902677,
  properties: {
    r'activeBooksAtEnd': PropertySchema(
      id: 0,
      name: r'activeBooksAtEnd',
      type: IsarType.long,
    ),
    r'dateKey': PropertySchema(
      id: 1,
      name: r'dateKey',
      type: IsarType.string,
    ),
    r'finishedBooks': PropertySchema(
      id: 2,
      name: r'finishedBooks',
      type: IsarType.long,
    ),
    r'hourSlots': PropertySchema(
      id: 3,
      name: r'hourSlots',
      type: IsarType.long,
    ),
    r'maxSessionSeconds': PropertySchema(
      id: 4,
      name: r'maxSessionSeconds',
      type: IsarType.long,
    ),
    r'mondayEarlyQualified': PropertySchema(
      id: 5,
      name: r'mondayEarlyQualified',
      type: IsarType.bool,
    ),
    r'pagesRead': PropertySchema(
      id: 6,
      name: r'pagesRead',
      type: IsarType.double,
    ),
    r'qualifiedSessions': PropertySchema(
      id: 7,
      name: r'qualifiedSessions',
      type: IsarType.long,
    ),
    r'readAfter22': PropertySchema(
      id: 8,
      name: r'readAfter22',
      type: IsarType.bool,
    ),
    r'readingSeconds': PropertySchema(
      id: 9,
      name: r'readingSeconds',
      type: IsarType.long,
    ),
    r'saturdaySeconds': PropertySchema(
      id: 10,
      name: r'saturdaySeconds',
      type: IsarType.long,
    ),
    r'sessionsCount': PropertySchema(
      id: 11,
      name: r'sessionsCount',
      type: IsarType.long,
    ),
    r'startedBooks': PropertySchema(
      id: 12,
      name: r'startedBooks',
      type: IsarType.long,
    ),
    r'sundaySessions': PropertySchema(
      id: 13,
      name: r'sundaySessions',
      type: IsarType.long,
    ),
    r'weekday': PropertySchema(
      id: 14,
      name: r'weekday',
      type: IsarType.long,
    )
  },
  estimateSize: _readingDailyStatsEstimateSize,
  serialize: _readingDailyStatsSerialize,
  deserialize: _readingDailyStatsDeserialize,
  deserializeProp: _readingDailyStatsDeserializeProp,
  idName: r'isarId',
  indexes: {
    r'dateKey': IndexSchema(
      id: 7975223786082927131,
      name: r'dateKey',
      unique: true,
      replace: true,
      properties: [
        IndexPropertySchema(
          name: r'dateKey',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _readingDailyStatsGetId,
  getLinks: _readingDailyStatsGetLinks,
  attach: _readingDailyStatsAttach,
  version: '3.1.0+1',
);

int _readingDailyStatsEstimateSize(
  ReadingDailyStats object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.dateKey.length * 3;
  return bytesCount;
}

void _readingDailyStatsSerialize(
  ReadingDailyStats object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeLong(offsets[0], object.activeBooksAtEnd);
  writer.writeString(offsets[1], object.dateKey);
  writer.writeLong(offsets[2], object.finishedBooks);
  writer.writeLong(offsets[3], object.hourSlots);
  writer.writeLong(offsets[4], object.maxSessionSeconds);
  writer.writeBool(offsets[5], object.mondayEarlyQualified);
  writer.writeDouble(offsets[6], object.pagesRead);
  writer.writeLong(offsets[7], object.qualifiedSessions);
  writer.writeBool(offsets[8], object.readAfter22);
  writer.writeLong(offsets[9], object.readingSeconds);
  writer.writeLong(offsets[10], object.saturdaySeconds);
  writer.writeLong(offsets[11], object.sessionsCount);
  writer.writeLong(offsets[12], object.startedBooks);
  writer.writeLong(offsets[13], object.sundaySessions);
  writer.writeLong(offsets[14], object.weekday);
}

ReadingDailyStats _readingDailyStatsDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = ReadingDailyStats(
    activeBooksAtEnd: reader.readLongOrNull(offsets[0]) ?? 0,
    dateKey: reader.readString(offsets[1]),
    finishedBooks: reader.readLongOrNull(offsets[2]) ?? 0,
    hourSlots: reader.readLongOrNull(offsets[3]) ?? 0,
    isarId: id,
    maxSessionSeconds: reader.readLongOrNull(offsets[4]) ?? 0,
    mondayEarlyQualified: reader.readBoolOrNull(offsets[5]) ?? false,
    pagesRead: reader.readDoubleOrNull(offsets[6]) ?? 0,
    qualifiedSessions: reader.readLongOrNull(offsets[7]) ?? 0,
    readAfter22: reader.readBoolOrNull(offsets[8]) ?? false,
    readingSeconds: reader.readLongOrNull(offsets[9]) ?? 0,
    saturdaySeconds: reader.readLongOrNull(offsets[10]) ?? 0,
    sessionsCount: reader.readLongOrNull(offsets[11]) ?? 0,
    startedBooks: reader.readLongOrNull(offsets[12]) ?? 0,
    sundaySessions: reader.readLongOrNull(offsets[13]) ?? 0,
    weekday: reader.readLongOrNull(offsets[14]) ?? 1,
  );
  return object;
}

P _readingDailyStatsDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 3:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 4:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 5:
      return (reader.readBoolOrNull(offset) ?? false) as P;
    case 6:
      return (reader.readDoubleOrNull(offset) ?? 0) as P;
    case 7:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 8:
      return (reader.readBoolOrNull(offset) ?? false) as P;
    case 9:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 10:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 11:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 12:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 13:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 14:
      return (reader.readLongOrNull(offset) ?? 1) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _readingDailyStatsGetId(ReadingDailyStats object) {
  return object.isarId;
}

List<IsarLinkBase<dynamic>> _readingDailyStatsGetLinks(
    ReadingDailyStats object) {
  return [];
}

void _readingDailyStatsAttach(
    IsarCollection<dynamic> col, Id id, ReadingDailyStats object) {
  object.isarId = id;
}

extension ReadingDailyStatsByIndex on IsarCollection<ReadingDailyStats> {
  Future<ReadingDailyStats?> getByDateKey(String dateKey) {
    return getByIndex(r'dateKey', [dateKey]);
  }

  ReadingDailyStats? getByDateKeySync(String dateKey) {
    return getByIndexSync(r'dateKey', [dateKey]);
  }

  Future<bool> deleteByDateKey(String dateKey) {
    return deleteByIndex(r'dateKey', [dateKey]);
  }

  bool deleteByDateKeySync(String dateKey) {
    return deleteByIndexSync(r'dateKey', [dateKey]);
  }

  Future<List<ReadingDailyStats?>> getAllByDateKey(List<String> dateKeyValues) {
    final values = dateKeyValues.map((e) => [e]).toList();
    return getAllByIndex(r'dateKey', values);
  }

  List<ReadingDailyStats?> getAllByDateKeySync(List<String> dateKeyValues) {
    final values = dateKeyValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'dateKey', values);
  }

  Future<int> deleteAllByDateKey(List<String> dateKeyValues) {
    final values = dateKeyValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'dateKey', values);
  }

  int deleteAllByDateKeySync(List<String> dateKeyValues) {
    final values = dateKeyValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'dateKey', values);
  }

  Future<Id> putByDateKey(ReadingDailyStats object) {
    return putByIndex(r'dateKey', object);
  }

  Id putByDateKeySync(ReadingDailyStats object, {bool saveLinks = true}) {
    return putByIndexSync(r'dateKey', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByDateKey(List<ReadingDailyStats> objects) {
    return putAllByIndex(r'dateKey', objects);
  }

  List<Id> putAllByDateKeySync(List<ReadingDailyStats> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'dateKey', objects, saveLinks: saveLinks);
  }
}

extension ReadingDailyStatsQueryWhereSort
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QWhere> {
  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhere> anyIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension ReadingDailyStatsQueryWhere
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QWhereClause> {
  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      isarIdEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: isarId,
        upper: isarId,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      isarIdNotEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      isarIdGreaterThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: isarId, includeLower: include),
      );
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      isarIdLessThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: isarId, includeUpper: include),
      );
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      isarIdBetween(
    Id lowerIsarId,
    Id upperIsarId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerIsarId,
        includeLower: includeLower,
        upper: upperIsarId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      dateKeyEqualTo(String dateKey) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'dateKey',
        value: [dateKey],
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterWhereClause>
      dateKeyNotEqualTo(String dateKey) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dateKey',
              lower: [],
              upper: [dateKey],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dateKey',
              lower: [dateKey],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dateKey',
              lower: [dateKey],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dateKey',
              lower: [],
              upper: [dateKey],
              includeUpper: false,
            ));
      }
    });
  }
}

extension ReadingDailyStatsQueryFilter
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QFilterCondition> {
  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      activeBooksAtEndEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'activeBooksAtEnd',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      activeBooksAtEndGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'activeBooksAtEnd',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      activeBooksAtEndLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'activeBooksAtEnd',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      activeBooksAtEndBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'activeBooksAtEnd',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'dateKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'dateKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'dateKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'dateKey',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'dateKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'dateKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'dateKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'dateKey',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'dateKey',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      dateKeyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'dateKey',
        value: '',
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      finishedBooksEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'finishedBooks',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      finishedBooksGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'finishedBooks',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      finishedBooksLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'finishedBooks',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      finishedBooksBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'finishedBooks',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      hourSlotsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'hourSlots',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      hourSlotsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'hourSlots',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      hourSlotsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'hourSlots',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      hourSlotsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'hourSlots',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      isarIdEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      isarIdGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      isarIdLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      isarIdBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'isarId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      maxSessionSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'maxSessionSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      maxSessionSecondsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'maxSessionSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      maxSessionSecondsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'maxSessionSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      maxSessionSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'maxSessionSeconds',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      mondayEarlyQualifiedEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'mondayEarlyQualified',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      pagesReadEqualTo(
    double value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'pagesRead',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      pagesReadGreaterThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'pagesRead',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      pagesReadLessThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'pagesRead',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      pagesReadBetween(
    double lower,
    double upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'pagesRead',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      qualifiedSessionsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'qualifiedSessions',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      qualifiedSessionsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'qualifiedSessions',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      qualifiedSessionsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'qualifiedSessions',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      qualifiedSessionsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'qualifiedSessions',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      readAfter22EqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'readAfter22',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      readingSecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'readingSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      readingSecondsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'readingSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      readingSecondsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'readingSeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      readingSecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'readingSeconds',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      saturdaySecondsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'saturdaySeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      saturdaySecondsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'saturdaySeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      saturdaySecondsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'saturdaySeconds',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      saturdaySecondsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'saturdaySeconds',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sessionsCountEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'sessionsCount',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sessionsCountGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'sessionsCount',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sessionsCountLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'sessionsCount',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sessionsCountBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'sessionsCount',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      startedBooksEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'startedBooks',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      startedBooksGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'startedBooks',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      startedBooksLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'startedBooks',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      startedBooksBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'startedBooks',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sundaySessionsEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'sundaySessions',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sundaySessionsGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'sundaySessions',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sundaySessionsLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'sundaySessions',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      sundaySessionsBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'sundaySessions',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      weekdayEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'weekday',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      weekdayGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'weekday',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      weekdayLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'weekday',
        value: value,
      ));
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterFilterCondition>
      weekdayBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'weekday',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }
}

extension ReadingDailyStatsQueryObject
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QFilterCondition> {}

extension ReadingDailyStatsQueryLinks
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QFilterCondition> {}

extension ReadingDailyStatsQuerySortBy
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QSortBy> {
  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByActiveBooksAtEnd() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeBooksAtEnd', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByActiveBooksAtEndDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeBooksAtEnd', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByDateKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dateKey', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByDateKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dateKey', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByFinishedBooks() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedBooks', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByFinishedBooksDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedBooks', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByHourSlots() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hourSlots', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByHourSlotsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hourSlots', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByMaxSessionSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxSessionSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByMaxSessionSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxSessionSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByMondayEarlyQualified() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mondayEarlyQualified', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByMondayEarlyQualifiedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mondayEarlyQualified', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByPagesRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByPagesReadDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByQualifiedSessions() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'qualifiedSessions', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByQualifiedSessionsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'qualifiedSessions', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByReadAfter22() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readAfter22', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByReadAfter22Desc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readAfter22', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByReadingSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readingSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByReadingSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readingSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortBySaturdaySeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saturdaySeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortBySaturdaySecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saturdaySeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortBySessionsCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionsCount', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortBySessionsCountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionsCount', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByStartedBooks() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedBooks', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByStartedBooksDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedBooks', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortBySundaySessions() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sundaySessions', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortBySundaySessionsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sundaySessions', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByWeekday() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'weekday', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      sortByWeekdayDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'weekday', Sort.desc);
    });
  }
}

extension ReadingDailyStatsQuerySortThenBy
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QSortThenBy> {
  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByActiveBooksAtEnd() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeBooksAtEnd', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByActiveBooksAtEndDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'activeBooksAtEnd', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByDateKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dateKey', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByDateKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dateKey', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByFinishedBooks() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedBooks', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByFinishedBooksDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedBooks', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByHourSlots() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hourSlots', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByHourSlotsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'hourSlots', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByIsarIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByMaxSessionSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxSessionSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByMaxSessionSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'maxSessionSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByMondayEarlyQualified() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mondayEarlyQualified', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByMondayEarlyQualifiedDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'mondayEarlyQualified', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByPagesRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByPagesReadDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'pagesRead', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByQualifiedSessions() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'qualifiedSessions', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByQualifiedSessionsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'qualifiedSessions', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByReadAfter22() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readAfter22', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByReadAfter22Desc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readAfter22', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByReadingSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readingSeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByReadingSecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'readingSeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenBySaturdaySeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saturdaySeconds', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenBySaturdaySecondsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'saturdaySeconds', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenBySessionsCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionsCount', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenBySessionsCountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sessionsCount', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByStartedBooks() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedBooks', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByStartedBooksDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'startedBooks', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenBySundaySessions() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sundaySessions', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenBySundaySessionsDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'sundaySessions', Sort.desc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByWeekday() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'weekday', Sort.asc);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QAfterSortBy>
      thenByWeekdayDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'weekday', Sort.desc);
    });
  }
}

extension ReadingDailyStatsQueryWhereDistinct
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct> {
  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByActiveBooksAtEnd() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'activeBooksAtEnd');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByDateKey({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'dateKey', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByFinishedBooks() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'finishedBooks');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByHourSlots() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'hourSlots');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByMaxSessionSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'maxSessionSeconds');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByMondayEarlyQualified() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'mondayEarlyQualified');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByPagesRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'pagesRead');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByQualifiedSessions() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'qualifiedSessions');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByReadAfter22() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'readAfter22');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByReadingSeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'readingSeconds');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctBySaturdaySeconds() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'saturdaySeconds');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctBySessionsCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'sessionsCount');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByStartedBooks() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'startedBooks');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctBySundaySessions() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'sundaySessions');
    });
  }

  QueryBuilder<ReadingDailyStats, ReadingDailyStats, QDistinct>
      distinctByWeekday() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'weekday');
    });
  }
}

extension ReadingDailyStatsQueryProperty
    on QueryBuilder<ReadingDailyStats, ReadingDailyStats, QQueryProperty> {
  QueryBuilder<ReadingDailyStats, int, QQueryOperations> isarIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isarId');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      activeBooksAtEndProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'activeBooksAtEnd');
    });
  }

  QueryBuilder<ReadingDailyStats, String, QQueryOperations> dateKeyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'dateKey');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      finishedBooksProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'finishedBooks');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations> hourSlotsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'hourSlots');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      maxSessionSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'maxSessionSeconds');
    });
  }

  QueryBuilder<ReadingDailyStats, bool, QQueryOperations>
      mondayEarlyQualifiedProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'mondayEarlyQualified');
    });
  }

  QueryBuilder<ReadingDailyStats, double, QQueryOperations>
      pagesReadProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'pagesRead');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      qualifiedSessionsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'qualifiedSessions');
    });
  }

  QueryBuilder<ReadingDailyStats, bool, QQueryOperations>
      readAfter22Property() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'readAfter22');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      readingSecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'readingSeconds');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      saturdaySecondsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'saturdaySeconds');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      sessionsCountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'sessionsCount');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      startedBooksProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'startedBooks');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations>
      sundaySessionsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'sundaySessions');
    });
  }

  QueryBuilder<ReadingDailyStats, int, QQueryOperations> weekdayProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'weekday');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetBookReadingHistoryCollection on Isar {
  IsarCollection<BookReadingHistory> get bookReadingHistorys =>
      this.collection();
}

const BookReadingHistorySchema = CollectionSchema(
  name: r'BookReadingHistory',
  id: 3199345757418713725,
  properties: {
    r'authorCountries': PropertySchema(
      id: 0,
      name: r'authorCountries',
      type: IsarType.stringList,
    ),
    r'authors': PropertySchema(
      id: 1,
      name: r'authors',
      type: IsarType.stringList,
    ),
    r'favoriteAtStart': PropertySchema(
      id: 2,
      name: r'favoriteAtStart',
      type: IsarType.bool,
    ),
    r'finishedAtMs': PropertySchema(
      id: 3,
      name: r'finishedAtMs',
      type: IsarType.longList,
    ),
    r'finishedCount': PropertySchema(
      id: 4,
      name: r'finishedCount',
      type: IsarType.long,
    ),
    r'firstStartedAt': PropertySchema(
      id: 5,
      name: r'firstStartedAt',
      type: IsarType.dateTime,
    ),
    r'formatsSeen': PropertySchema(
      id: 6,
      name: r'formatsSeen',
      type: IsarType.stringList,
    ),
    r'genresAtRead': PropertySchema(
      id: 7,
      name: r'genresAtRead',
      type: IsarType.stringList,
    ),
    r'itemId': PropertySchema(
      id: 8,
      name: r'itemId',
      type: IsarType.string,
    ),
    r'language': PropertySchema(
      id: 9,
      name: r'language',
      type: IsarType.string,
    ),
    r'lastPage': PropertySchema(
      id: 10,
      name: r'lastPage',
      type: IsarType.long,
    ),
    r'lastProgress': PropertySchema(
      id: 11,
      name: r'lastProgress',
      type: IsarType.double,
    ),
    r'lastReadAt': PropertySchema(
      id: 12,
      name: r'lastReadAt',
      type: IsarType.dateTime,
    ),
    r'publicationYear': PropertySchema(
      id: 13,
      name: r'publicationYear',
      type: IsarType.long,
    ),
    r'seriesName': PropertySchema(
      id: 14,
      name: r'seriesName',
      type: IsarType.string,
    ),
    r'title': PropertySchema(
      id: 15,
      name: r'title',
      type: IsarType.string,
    ),
    r'totalPages': PropertySchema(
      id: 16,
      name: r'totalPages',
      type: IsarType.double,
    )
  },
  estimateSize: _bookReadingHistoryEstimateSize,
  serialize: _bookReadingHistorySerialize,
  deserialize: _bookReadingHistoryDeserialize,
  deserializeProp: _bookReadingHistoryDeserializeProp,
  idName: r'isarId',
  indexes: {
    r'itemId': IndexSchema(
      id: -5342806140158601489,
      name: r'itemId',
      unique: true,
      replace: true,
      properties: [
        IndexPropertySchema(
          name: r'itemId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _bookReadingHistoryGetId,
  getLinks: _bookReadingHistoryGetLinks,
  attach: _bookReadingHistoryAttach,
  version: '3.1.0+1',
);

int _bookReadingHistoryEstimateSize(
  BookReadingHistory object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.authorCountries.length * 3;
  {
    for (var i = 0; i < object.authorCountries.length; i++) {
      final value = object.authorCountries[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.authors.length * 3;
  {
    for (var i = 0; i < object.authors.length; i++) {
      final value = object.authors[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.finishedAtMs.length * 8;
  bytesCount += 3 + object.formatsSeen.length * 3;
  {
    for (var i = 0; i < object.formatsSeen.length; i++) {
      final value = object.formatsSeen[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.genresAtRead.length * 3;
  {
    for (var i = 0; i < object.genresAtRead.length; i++) {
      final value = object.genresAtRead[i];
      bytesCount += value.length * 3;
    }
  }
  bytesCount += 3 + object.itemId.length * 3;
  bytesCount += 3 + object.language.length * 3;
  bytesCount += 3 + object.seriesName.length * 3;
  bytesCount += 3 + object.title.length * 3;
  return bytesCount;
}

void _bookReadingHistorySerialize(
  BookReadingHistory object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeStringList(offsets[0], object.authorCountries);
  writer.writeStringList(offsets[1], object.authors);
  writer.writeBool(offsets[2], object.favoriteAtStart);
  writer.writeLongList(offsets[3], object.finishedAtMs);
  writer.writeLong(offsets[4], object.finishedCount);
  writer.writeDateTime(offsets[5], object.firstStartedAt);
  writer.writeStringList(offsets[6], object.formatsSeen);
  writer.writeStringList(offsets[7], object.genresAtRead);
  writer.writeString(offsets[8], object.itemId);
  writer.writeString(offsets[9], object.language);
  writer.writeLong(offsets[10], object.lastPage);
  writer.writeDouble(offsets[11], object.lastProgress);
  writer.writeDateTime(offsets[12], object.lastReadAt);
  writer.writeLong(offsets[13], object.publicationYear);
  writer.writeString(offsets[14], object.seriesName);
  writer.writeString(offsets[15], object.title);
  writer.writeDouble(offsets[16], object.totalPages);
}

BookReadingHistory _bookReadingHistoryDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = BookReadingHistory(
    authorCountries: reader.readStringList(offsets[0]) ?? const [],
    authors: reader.readStringList(offsets[1]) ?? const [],
    favoriteAtStart: reader.readBoolOrNull(offsets[2]) ?? false,
    finishedAtMs: reader.readLongList(offsets[3]) ?? const [],
    finishedCount: reader.readLongOrNull(offsets[4]) ?? 0,
    firstStartedAt: reader.readDateTimeOrNull(offsets[5]),
    formatsSeen: reader.readStringList(offsets[6]) ?? const [],
    genresAtRead: reader.readStringList(offsets[7]) ?? const [],
    isarId: id,
    itemId: reader.readString(offsets[8]),
    language: reader.readStringOrNull(offsets[9]) ?? '',
    lastPage: reader.readLongOrNull(offsets[10]) ?? 0,
    lastProgress: reader.readDoubleOrNull(offsets[11]) ?? 0,
    lastReadAt: reader.readDateTimeOrNull(offsets[12]),
    publicationYear: reader.readLongOrNull(offsets[13]) ?? 0,
    seriesName: reader.readStringOrNull(offsets[14]) ?? '',
    title: reader.readStringOrNull(offsets[15]) ?? '',
    totalPages: reader.readDoubleOrNull(offsets[16]) ?? 0,
  );
  return object;
}

P _bookReadingHistoryDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readStringList(offset) ?? const []) as P;
    case 1:
      return (reader.readStringList(offset) ?? const []) as P;
    case 2:
      return (reader.readBoolOrNull(offset) ?? false) as P;
    case 3:
      return (reader.readLongList(offset) ?? const []) as P;
    case 4:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 5:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 6:
      return (reader.readStringList(offset) ?? const []) as P;
    case 7:
      return (reader.readStringList(offset) ?? const []) as P;
    case 8:
      return (reader.readString(offset)) as P;
    case 9:
      return (reader.readStringOrNull(offset) ?? '') as P;
    case 10:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 11:
      return (reader.readDoubleOrNull(offset) ?? 0) as P;
    case 12:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 13:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    case 14:
      return (reader.readStringOrNull(offset) ?? '') as P;
    case 15:
      return (reader.readStringOrNull(offset) ?? '') as P;
    case 16:
      return (reader.readDoubleOrNull(offset) ?? 0) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _bookReadingHistoryGetId(BookReadingHistory object) {
  return object.isarId;
}

List<IsarLinkBase<dynamic>> _bookReadingHistoryGetLinks(
    BookReadingHistory object) {
  return [];
}

void _bookReadingHistoryAttach(
    IsarCollection<dynamic> col, Id id, BookReadingHistory object) {
  object.isarId = id;
}

extension BookReadingHistoryByIndex on IsarCollection<BookReadingHistory> {
  Future<BookReadingHistory?> getByItemId(String itemId) {
    return getByIndex(r'itemId', [itemId]);
  }

  BookReadingHistory? getByItemIdSync(String itemId) {
    return getByIndexSync(r'itemId', [itemId]);
  }

  Future<bool> deleteByItemId(String itemId) {
    return deleteByIndex(r'itemId', [itemId]);
  }

  bool deleteByItemIdSync(String itemId) {
    return deleteByIndexSync(r'itemId', [itemId]);
  }

  Future<List<BookReadingHistory?>> getAllByItemId(List<String> itemIdValues) {
    final values = itemIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'itemId', values);
  }

  List<BookReadingHistory?> getAllByItemIdSync(List<String> itemIdValues) {
    final values = itemIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'itemId', values);
  }

  Future<int> deleteAllByItemId(List<String> itemIdValues) {
    final values = itemIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'itemId', values);
  }

  int deleteAllByItemIdSync(List<String> itemIdValues) {
    final values = itemIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'itemId', values);
  }

  Future<Id> putByItemId(BookReadingHistory object) {
    return putByIndex(r'itemId', object);
  }

  Id putByItemIdSync(BookReadingHistory object, {bool saveLinks = true}) {
    return putByIndexSync(r'itemId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByItemId(List<BookReadingHistory> objects) {
    return putAllByIndex(r'itemId', objects);
  }

  List<Id> putAllByItemIdSync(List<BookReadingHistory> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'itemId', objects, saveLinks: saveLinks);
  }
}

extension BookReadingHistoryQueryWhereSort
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QWhere> {
  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhere>
      anyIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension BookReadingHistoryQueryWhere
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QWhereClause> {
  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      isarIdEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: isarId,
        upper: isarId,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      isarIdNotEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      isarIdGreaterThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: isarId, includeLower: include),
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      isarIdLessThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: isarId, includeUpper: include),
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      isarIdBetween(
    Id lowerIsarId,
    Id upperIsarId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerIsarId,
        includeLower: includeLower,
        upper: upperIsarId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      itemIdEqualTo(String itemId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'itemId',
        value: [itemId],
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterWhereClause>
      itemIdNotEqualTo(String itemId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [],
              upper: [itemId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [itemId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [itemId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'itemId',
              lower: [],
              upper: [itemId],
              includeUpper: false,
            ));
      }
    });
  }
}

extension BookReadingHistoryQueryFilter
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QFilterCondition> {
  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'authorCountries',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'authorCountries',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'authorCountries',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'authorCountries',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'authorCountries',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'authorCountries',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementContains(String value,
          {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'authorCountries',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementMatches(String pattern,
          {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'authorCountries',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'authorCountries',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesElementIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'authorCountries',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authorCountries',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authorCountries',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authorCountries',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authorCountries',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authorCountries',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorCountriesLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authorCountries',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'authors',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'authors',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'authors',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'authors',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'authors',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'authors',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'authors',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'authors',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'authors',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsElementIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'authors',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authors',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authors',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authors',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authors',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authors',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      authorsLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'authors',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      favoriteAtStartEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'favoriteAtStart',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsElementEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'finishedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsElementGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'finishedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsElementLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'finishedAtMs',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsElementBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'finishedAtMs',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'finishedAtMs',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'finishedAtMs',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'finishedAtMs',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'finishedAtMs',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'finishedAtMs',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedAtMsLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'finishedAtMs',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedCountEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'finishedCount',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedCountGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'finishedCount',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedCountLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'finishedCount',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      finishedCountBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'finishedCount',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      firstStartedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'firstStartedAt',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      firstStartedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'firstStartedAt',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      firstStartedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'firstStartedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      firstStartedAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'firstStartedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      firstStartedAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'firstStartedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      firstStartedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'firstStartedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'formatsSeen',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'formatsSeen',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'formatsSeen',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'formatsSeen',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'formatsSeen',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'formatsSeen',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'formatsSeen',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'formatsSeen',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'formatsSeen',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenElementIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'formatsSeen',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'formatsSeen',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'formatsSeen',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'formatsSeen',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'formatsSeen',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'formatsSeen',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      formatsSeenLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'formatsSeen',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'genresAtRead',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'genresAtRead',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'genresAtRead',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'genresAtRead',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'genresAtRead',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'genresAtRead',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'genresAtRead',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'genresAtRead',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'genresAtRead',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadElementIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'genresAtRead',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadLengthEqualTo(int length) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'genresAtRead',
        length,
        true,
        length,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'genresAtRead',
        0,
        true,
        0,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'genresAtRead',
        0,
        false,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadLengthLessThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'genresAtRead',
        0,
        true,
        length,
        include,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadLengthGreaterThan(
    int length, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'genresAtRead',
        length,
        include,
        999999,
        true,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      genresAtReadLengthBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.listLength(
        r'genresAtRead',
        lower,
        includeLower,
        upper,
        includeUpper,
      );
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      isarIdEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      isarIdGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      isarIdLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      isarIdBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'isarId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'itemId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'itemId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'itemId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'itemId',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      itemIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'itemId',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'language',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'language',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'language',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'language',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'language',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'language',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'language',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'language',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'language',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      languageIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'language',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastPageEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'lastPage',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastPageGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'lastPage',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastPageLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'lastPage',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastPageBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'lastPage',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastProgressEqualTo(
    double value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'lastProgress',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastProgressGreaterThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'lastProgress',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastProgressLessThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'lastProgress',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastProgressBetween(
    double lower,
    double upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'lastProgress',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastReadAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'lastReadAt',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastReadAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'lastReadAt',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastReadAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'lastReadAt',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastReadAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'lastReadAt',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastReadAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'lastReadAt',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      lastReadAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'lastReadAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      publicationYearEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'publicationYear',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      publicationYearGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'publicationYear',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      publicationYearLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'publicationYear',
        value: value,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      publicationYearBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'publicationYear',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'seriesName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'seriesName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'seriesName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'seriesName',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'seriesName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'seriesName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'seriesName',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'seriesName',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'seriesName',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      seriesNameIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'seriesName',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'title',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'title',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'title',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'title',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      titleIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'title',
        value: '',
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      totalPagesEqualTo(
    double value, {
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'totalPages',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      totalPagesGreaterThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'totalPages',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      totalPagesLessThan(
    double value, {
    bool include = false,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'totalPages',
        value: value,
        epsilon: epsilon,
      ));
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterFilterCondition>
      totalPagesBetween(
    double lower,
    double upper, {
    bool includeLower = true,
    bool includeUpper = true,
    double epsilon = Query.epsilon,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'totalPages',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        epsilon: epsilon,
      ));
    });
  }
}

extension BookReadingHistoryQueryObject
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QFilterCondition> {}

extension BookReadingHistoryQueryLinks
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QFilterCondition> {}

extension BookReadingHistoryQuerySortBy
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QSortBy> {
  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByFavoriteAtStart() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'favoriteAtStart', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByFavoriteAtStartDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'favoriteAtStart', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByFinishedCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedCount', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByFinishedCountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedCount', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByFirstStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'firstStartedAt', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByFirstStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'firstStartedAt', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByItemId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByItemIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLanguage() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'language', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLanguageDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'language', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLastPage() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastPage', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLastPageDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastPage', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLastProgress() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastProgress', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLastProgressDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastProgress', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLastReadAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastReadAt', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByLastReadAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastReadAt', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByPublicationYear() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'publicationYear', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByPublicationYearDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'publicationYear', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortBySeriesName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'seriesName', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortBySeriesNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'seriesName', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByTitle() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByTitleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByTotalPages() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalPages', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      sortByTotalPagesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalPages', Sort.desc);
    });
  }
}

extension BookReadingHistoryQuerySortThenBy
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QSortThenBy> {
  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByFavoriteAtStart() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'favoriteAtStart', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByFavoriteAtStartDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'favoriteAtStart', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByFinishedCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedCount', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByFinishedCountDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'finishedCount', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByFirstStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'firstStartedAt', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByFirstStartedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'firstStartedAt', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByIsarIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByItemId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByItemIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'itemId', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLanguage() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'language', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLanguageDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'language', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLastPage() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastPage', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLastPageDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastPage', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLastProgress() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastProgress', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLastProgressDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastProgress', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLastReadAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastReadAt', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByLastReadAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'lastReadAt', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByPublicationYear() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'publicationYear', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByPublicationYearDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'publicationYear', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenBySeriesName() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'seriesName', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenBySeriesNameDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'seriesName', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByTitle() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByTitleDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'title', Sort.desc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByTotalPages() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalPages', Sort.asc);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QAfterSortBy>
      thenByTotalPagesDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'totalPages', Sort.desc);
    });
  }
}

extension BookReadingHistoryQueryWhereDistinct
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct> {
  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByAuthorCountries() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'authorCountries');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByAuthors() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'authors');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByFavoriteAtStart() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'favoriteAtStart');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByFinishedAtMs() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'finishedAtMs');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByFinishedCount() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'finishedCount');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByFirstStartedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'firstStartedAt');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByFormatsSeen() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'formatsSeen');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByGenresAtRead() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'genresAtRead');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByItemId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'itemId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByLanguage({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'language', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByLastPage() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'lastPage');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByLastProgress() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'lastProgress');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByLastReadAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'lastReadAt');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByPublicationYear() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'publicationYear');
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctBySeriesName({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'seriesName', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByTitle({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'title', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<BookReadingHistory, BookReadingHistory, QDistinct>
      distinctByTotalPages() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'totalPages');
    });
  }
}

extension BookReadingHistoryQueryProperty
    on QueryBuilder<BookReadingHistory, BookReadingHistory, QQueryProperty> {
  QueryBuilder<BookReadingHistory, int, QQueryOperations> isarIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isarId');
    });
  }

  QueryBuilder<BookReadingHistory, List<String>, QQueryOperations>
      authorCountriesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'authorCountries');
    });
  }

  QueryBuilder<BookReadingHistory, List<String>, QQueryOperations>
      authorsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'authors');
    });
  }

  QueryBuilder<BookReadingHistory, bool, QQueryOperations>
      favoriteAtStartProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'favoriteAtStart');
    });
  }

  QueryBuilder<BookReadingHistory, List<int>, QQueryOperations>
      finishedAtMsProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'finishedAtMs');
    });
  }

  QueryBuilder<BookReadingHistory, int, QQueryOperations>
      finishedCountProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'finishedCount');
    });
  }

  QueryBuilder<BookReadingHistory, DateTime?, QQueryOperations>
      firstStartedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'firstStartedAt');
    });
  }

  QueryBuilder<BookReadingHistory, List<String>, QQueryOperations>
      formatsSeenProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'formatsSeen');
    });
  }

  QueryBuilder<BookReadingHistory, List<String>, QQueryOperations>
      genresAtReadProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'genresAtRead');
    });
  }

  QueryBuilder<BookReadingHistory, String, QQueryOperations> itemIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'itemId');
    });
  }

  QueryBuilder<BookReadingHistory, String, QQueryOperations>
      languageProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'language');
    });
  }

  QueryBuilder<BookReadingHistory, int, QQueryOperations> lastPageProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lastPage');
    });
  }

  QueryBuilder<BookReadingHistory, double, QQueryOperations>
      lastProgressProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lastProgress');
    });
  }

  QueryBuilder<BookReadingHistory, DateTime?, QQueryOperations>
      lastReadAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'lastReadAt');
    });
  }

  QueryBuilder<BookReadingHistory, int, QQueryOperations>
      publicationYearProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'publicationYear');
    });
  }

  QueryBuilder<BookReadingHistory, String, QQueryOperations>
      seriesNameProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'seriesName');
    });
  }

  QueryBuilder<BookReadingHistory, String, QQueryOperations> titleProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'title');
    });
  }

  QueryBuilder<BookReadingHistory, double, QQueryOperations>
      totalPagesProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'totalPages');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetAchievementCounterCollection on Isar {
  IsarCollection<AchievementCounter> get achievementCounters =>
      this.collection();
}

const AchievementCounterSchema = CollectionSchema(
  name: r'AchievementCounter',
  id: 842731410706974528,
  properties: {
    r'dirty': PropertySchema(
      id: 0,
      name: r'dirty',
      type: IsarType.bool,
    ),
    r'key': PropertySchema(
      id: 1,
      name: r'key',
      type: IsarType.string,
    ),
    r'updatedAt': PropertySchema(
      id: 2,
      name: r'updatedAt',
      type: IsarType.dateTime,
    ),
    r'value': PropertySchema(
      id: 3,
      name: r'value',
      type: IsarType.long,
    )
  },
  estimateSize: _achievementCounterEstimateSize,
  serialize: _achievementCounterSerialize,
  deserialize: _achievementCounterDeserialize,
  deserializeProp: _achievementCounterDeserializeProp,
  idName: r'isarId',
  indexes: {
    r'key': IndexSchema(
      id: -4906094122524121629,
      name: r'key',
      unique: true,
      replace: true,
      properties: [
        IndexPropertySchema(
          name: r'key',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'dirty': IndexSchema(
      id: 624608328996418504,
      name: r'dirty',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'dirty',
          type: IndexType.value,
          caseSensitive: false,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _achievementCounterGetId,
  getLinks: _achievementCounterGetLinks,
  attach: _achievementCounterAttach,
  version: '3.1.0+1',
);

int _achievementCounterEstimateSize(
  AchievementCounter object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.key.length * 3;
  return bytesCount;
}

void _achievementCounterSerialize(
  AchievementCounter object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeBool(offsets[0], object.dirty);
  writer.writeString(offsets[1], object.key);
  writer.writeDateTime(offsets[2], object.updatedAt);
  writer.writeLong(offsets[3], object.value);
}

AchievementCounter _achievementCounterDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = AchievementCounter(
    dirty: reader.readBoolOrNull(offsets[0]) ?? true,
    isarId: id,
    key: reader.readString(offsets[1]),
    updatedAt: reader.readDateTime(offsets[2]),
    value: reader.readLongOrNull(offsets[3]) ?? 0,
  );
  return object;
}

P _achievementCounterDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readBoolOrNull(offset) ?? true) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readDateTime(offset)) as P;
    case 3:
      return (reader.readLongOrNull(offset) ?? 0) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _achievementCounterGetId(AchievementCounter object) {
  return object.isarId;
}

List<IsarLinkBase<dynamic>> _achievementCounterGetLinks(
    AchievementCounter object) {
  return [];
}

void _achievementCounterAttach(
    IsarCollection<dynamic> col, Id id, AchievementCounter object) {
  object.isarId = id;
}

extension AchievementCounterByIndex on IsarCollection<AchievementCounter> {
  Future<AchievementCounter?> getByKey(String key) {
    return getByIndex(r'key', [key]);
  }

  AchievementCounter? getByKeySync(String key) {
    return getByIndexSync(r'key', [key]);
  }

  Future<bool> deleteByKey(String key) {
    return deleteByIndex(r'key', [key]);
  }

  bool deleteByKeySync(String key) {
    return deleteByIndexSync(r'key', [key]);
  }

  Future<List<AchievementCounter?>> getAllByKey(List<String> keyValues) {
    final values = keyValues.map((e) => [e]).toList();
    return getAllByIndex(r'key', values);
  }

  List<AchievementCounter?> getAllByKeySync(List<String> keyValues) {
    final values = keyValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'key', values);
  }

  Future<int> deleteAllByKey(List<String> keyValues) {
    final values = keyValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'key', values);
  }

  int deleteAllByKeySync(List<String> keyValues) {
    final values = keyValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'key', values);
  }

  Future<Id> putByKey(AchievementCounter object) {
    return putByIndex(r'key', object);
  }

  Id putByKeySync(AchievementCounter object, {bool saveLinks = true}) {
    return putByIndexSync(r'key', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByKey(List<AchievementCounter> objects) {
    return putAllByIndex(r'key', objects);
  }

  List<Id> putAllByKeySync(List<AchievementCounter> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'key', objects, saveLinks: saveLinks);
  }
}

extension AchievementCounterQueryWhereSort
    on QueryBuilder<AchievementCounter, AchievementCounter, QWhere> {
  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhere>
      anyIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhere> anyDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        const IndexWhereClause.any(indexName: r'dirty'),
      );
    });
  }
}

extension AchievementCounterQueryWhere
    on QueryBuilder<AchievementCounter, AchievementCounter, QWhereClause> {
  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      isarIdEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: isarId,
        upper: isarId,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      isarIdNotEqualTo(Id isarId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: isarId, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: isarId, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      isarIdGreaterThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: isarId, includeLower: include),
      );
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      isarIdLessThan(Id isarId, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: isarId, includeUpper: include),
      );
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      isarIdBetween(
    Id lowerIsarId,
    Id upperIsarId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerIsarId,
        includeLower: includeLower,
        upper: upperIsarId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      keyEqualTo(String key) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'key',
        value: [key],
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      keyNotEqualTo(String key) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'key',
              lower: [],
              upper: [key],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'key',
              lower: [key],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'key',
              lower: [key],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'key',
              lower: [],
              upper: [key],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      dirtyEqualTo(bool dirty) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'dirty',
        value: [dirty],
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterWhereClause>
      dirtyNotEqualTo(bool dirty) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [],
              upper: [dirty],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [dirty],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [dirty],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'dirty',
              lower: [],
              upper: [dirty],
              includeUpper: false,
            ));
      }
    });
  }
}

extension AchievementCounterQueryFilter
    on QueryBuilder<AchievementCounter, AchievementCounter, QFilterCondition> {
  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      dirtyEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'dirty',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      isarIdEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      isarIdGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      isarIdLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'isarId',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      isarIdBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'isarId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'key',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'key',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'key',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'key',
        value: '',
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      keyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'key',
        value: '',
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      updatedAtEqualTo(DateTime value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'updatedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      updatedAtGreaterThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'updatedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      updatedAtLessThan(
    DateTime value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'updatedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      updatedAtBetween(
    DateTime lower,
    DateTime upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'updatedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      valueEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'value',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      valueGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'value',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      valueLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'value',
        value: value,
      ));
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterFilterCondition>
      valueBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'value',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }
}

extension AchievementCounterQueryObject
    on QueryBuilder<AchievementCounter, AchievementCounter, QFilterCondition> {}

extension AchievementCounterQueryLinks
    on QueryBuilder<AchievementCounter, AchievementCounter, QFilterCondition> {}

extension AchievementCounterQuerySortBy
    on QueryBuilder<AchievementCounter, AchievementCounter, QSortBy> {
  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByDirtyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'key', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'key', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByUpdatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByValue() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'value', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      sortByValueDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'value', Sort.desc);
    });
  }
}

extension AchievementCounterQuerySortThenBy
    on QueryBuilder<AchievementCounter, AchievementCounter, QSortThenBy> {
  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByDirtyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'dirty', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByIsarId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByIsarIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'isarId', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'key', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'key', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByUpdatedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'updatedAt', Sort.desc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByValue() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'value', Sort.asc);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QAfterSortBy>
      thenByValueDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'value', Sort.desc);
    });
  }
}

extension AchievementCounterQueryWhereDistinct
    on QueryBuilder<AchievementCounter, AchievementCounter, QDistinct> {
  QueryBuilder<AchievementCounter, AchievementCounter, QDistinct>
      distinctByDirty() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'dirty');
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QDistinct> distinctByKey(
      {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'key', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QDistinct>
      distinctByUpdatedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'updatedAt');
    });
  }

  QueryBuilder<AchievementCounter, AchievementCounter, QDistinct>
      distinctByValue() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'value');
    });
  }
}

extension AchievementCounterQueryProperty
    on QueryBuilder<AchievementCounter, AchievementCounter, QQueryProperty> {
  QueryBuilder<AchievementCounter, int, QQueryOperations> isarIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'isarId');
    });
  }

  QueryBuilder<AchievementCounter, bool, QQueryOperations> dirtyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'dirty');
    });
  }

  QueryBuilder<AchievementCounter, String, QQueryOperations> keyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'key');
    });
  }

  QueryBuilder<AchievementCounter, DateTime, QQueryOperations>
      updatedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'updatedAt');
    });
  }

  QueryBuilder<AchievementCounter, int, QQueryOperations> valueProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'value');
    });
  }
}
