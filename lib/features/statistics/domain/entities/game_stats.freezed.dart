// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'game_stats.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$GameStats {

 String get gameId; List<CompetitorStats> get byCompetitor; String get gameType; String? get winnerCompetitorId; bool get endedEarly;
/// Create a copy of GameStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GameStatsCopyWith<GameStats> get copyWith => _$GameStatsCopyWithImpl<GameStats>(this as GameStats, _$identity);

  /// Serializes this GameStats to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GameStats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GameStats&&(identical(other.gameId, _this.gameId) || other.gameId == _this.gameId)&&const DeepCollectionEquality().equals(other.byCompetitor, _this.byCompetitor)&&(identical(other.gameType, _this.gameType) || other.gameType == _this.gameType)&&(identical(other.winnerCompetitorId, _this.winnerCompetitorId) || other.winnerCompetitorId == _this.winnerCompetitorId)&&(identical(other.endedEarly, _this.endedEarly) || other.endedEarly == _this.endedEarly));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GameStats;
  return Object.hash(runtimeType,_this.gameId,const DeepCollectionEquality().hash(_this.byCompetitor),_this.gameType,_this.winnerCompetitorId,_this.endedEarly);
}

@override
String toString() {
  final _this = this as GameStats;
  return 'GameStats(gameId: ${_this.gameId}, byCompetitor: ${_this.byCompetitor}, gameType: ${_this.gameType}, winnerCompetitorId: ${_this.winnerCompetitorId}, endedEarly: ${_this.endedEarly})';
}


}

/// @nodoc
abstract mixin class $GameStatsCopyWith<$Res>  {
  factory $GameStatsCopyWith(GameStats value, $Res Function(GameStats) _then) = _$GameStatsCopyWithImpl;
@useResult
$Res call({
 String gameId, List<CompetitorStats> byCompetitor, String gameType, String? winnerCompetitorId, bool endedEarly
});




}
/// @nodoc
class _$GameStatsCopyWithImpl<$Res>
    implements $GameStatsCopyWith<$Res> {
  _$GameStatsCopyWithImpl(this._self, this._then);

  final GameStats _self;
  final $Res Function(GameStats) _then;

/// Create a copy of GameStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? gameId = null,Object? byCompetitor = null,Object? gameType = null,Object? winnerCompetitorId = freezed,Object? endedEarly = null,}) {
  return _then(GameStats(
gameId: null == gameId ? _self.gameId : gameId // ignore: cast_nullable_to_non_nullable
as String,byCompetitor: null == byCompetitor ? _self.byCompetitor : byCompetitor // ignore: cast_nullable_to_non_nullable
as List<CompetitorStats>,gameType: null == gameType ? _self.gameType : gameType // ignore: cast_nullable_to_non_nullable
as String,winnerCompetitorId: freezed == winnerCompetitorId ? _self.winnerCompetitorId : winnerCompetitorId // ignore: cast_nullable_to_non_nullable
as String?,endedEarly: null == endedEarly ? _self.endedEarly : endedEarly // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [GameStats].
extension GameStatsPatterns on GameStats {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GameStats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GameStats() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GameStats value)  $default,){
final _that = this;
switch (_that) {
case _GameStats():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GameStats value)?  $default,){
final _that = this;
switch (_that) {
case _GameStats() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String gameId,  List<CompetitorStats> byCompetitor,  String gameType,  String? winnerCompetitorId,  bool endedEarly)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GameStats() when $default != null:
return $default(_that.gameId,_that.byCompetitor,_that.gameType,_that.winnerCompetitorId,_that.endedEarly);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String gameId,  List<CompetitorStats> byCompetitor,  String gameType,  String? winnerCompetitorId,  bool endedEarly)  $default,) {final _that = this;
switch (_that) {
case _GameStats():
return $default(_that.gameId,_that.byCompetitor,_that.gameType,_that.winnerCompetitorId,_that.endedEarly);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String gameId,  List<CompetitorStats> byCompetitor,  String gameType,  String? winnerCompetitorId,  bool endedEarly)?  $default,) {final _that = this;
switch (_that) {
case _GameStats() when $default != null:
return $default(_that.gameId,_that.byCompetitor,_that.gameType,_that.winnerCompetitorId,_that.endedEarly);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GameStats implements GameStats {
  const _GameStats({required this.gameId, required  List<CompetitorStats> byCompetitor, this.gameType = '', this.winnerCompetitorId, this.endedEarly = false}): _byCompetitor = byCompetitor;
  factory _GameStats.fromJson(Map<String, dynamic> json) => _$GameStatsFromJson(json);

@override final  String gameId;
 final  List<CompetitorStats> _byCompetitor;
@override List<CompetitorStats> get byCompetitor {
  if (_byCompetitor is EqualUnmodifiableListView) return _byCompetitor;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_byCompetitor);
}

@override@JsonKey() final  String gameType;
@override final  String? winnerCompetitorId;
@override@JsonKey() final  bool endedEarly;

/// Create a copy of GameStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GameStatsCopyWith<_GameStats> get copyWith => __$GameStatsCopyWithImpl<_GameStats>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GameStatsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GameStats&&(identical(other.gameId, gameId) || other.gameId == gameId)&&const DeepCollectionEquality().equals(other.byCompetitor, _byCompetitor)&&(identical(other.gameType, gameType) || other.gameType == gameType)&&(identical(other.winnerCompetitorId, winnerCompetitorId) || other.winnerCompetitorId == winnerCompetitorId)&&(identical(other.endedEarly, endedEarly) || other.endedEarly == endedEarly));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,gameId,const DeepCollectionEquality().hash(_byCompetitor),gameType,winnerCompetitorId,endedEarly);
}

@override
String toString() {
    return 'GameStats(gameId: $gameId, byCompetitor: $byCompetitor, gameType: $gameType, winnerCompetitorId: $winnerCompetitorId, endedEarly: $endedEarly)';
}


}

/// @nodoc
abstract mixin class _$GameStatsCopyWith<$Res> implements $GameStatsCopyWith<$Res> {
  factory _$GameStatsCopyWith(_GameStats value, $Res Function(_GameStats) _then) = __$GameStatsCopyWithImpl;
@override @useResult
$Res call({
 String gameId, List<CompetitorStats> byCompetitor, String gameType, String? winnerCompetitorId, bool endedEarly
});




}
/// @nodoc
class __$GameStatsCopyWithImpl<$Res>
    implements _$GameStatsCopyWith<$Res> {
  __$GameStatsCopyWithImpl(this._self, this._then);

  final _GameStats _self;
  final $Res Function(_GameStats) _then;

/// Create a copy of GameStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? gameId = null,Object? byCompetitor = null,Object? gameType = null,Object? winnerCompetitorId = freezed,Object? endedEarly = null,}) {
  return _then(_GameStats(
gameId: null == gameId ? _self.gameId : gameId // ignore: cast_nullable_to_non_nullable
as String,byCompetitor: null == byCompetitor ? _self._byCompetitor : byCompetitor // ignore: cast_nullable_to_non_nullable
as List<CompetitorStats>,gameType: null == gameType ? _self.gameType : gameType // ignore: cast_nullable_to_non_nullable
as String,winnerCompetitorId: freezed == winnerCompetitorId ? _self.winnerCompetitorId : winnerCompetitorId // ignore: cast_nullable_to_non_nullable
as String?,endedEarly: null == endedEarly ? _self.endedEarly : endedEarly // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$CompetitorStats {

 String get competitorId; String get competitorName; List<PlayerTurnStats> get byPlayer; double get threeDartAverage; int get legsWon; int get totalDartsThrown; double? get checkoutPercentage; int? get highestCheckout; int get oneEightyTurns; int get sixtyPlusTurns; int get oneHundredPlusTurns; int get oneFortyPlusTurns; double? get marksPerRound; double? get firstNineMarksPerRound; int get fiveMarkTurns; int get sixMarkTurns; int get sevenMarkTurns; int get eightMarkTurns; int get nineMarkTurns; int? get finalScore;
/// Create a copy of CompetitorStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CompetitorStatsCopyWith<CompetitorStats> get copyWith => _$CompetitorStatsCopyWithImpl<CompetitorStats>(this as CompetitorStats, _$identity);

  /// Serializes this CompetitorStats to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CompetitorStats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CompetitorStats&&(identical(other.competitorId, _this.competitorId) || other.competitorId == _this.competitorId)&&(identical(other.competitorName, _this.competitorName) || other.competitorName == _this.competitorName)&&const DeepCollectionEquality().equals(other.byPlayer, _this.byPlayer)&&(identical(other.threeDartAverage, _this.threeDartAverage) || other.threeDartAverage == _this.threeDartAverage)&&(identical(other.legsWon, _this.legsWon) || other.legsWon == _this.legsWon)&&(identical(other.totalDartsThrown, _this.totalDartsThrown) || other.totalDartsThrown == _this.totalDartsThrown)&&(identical(other.checkoutPercentage, _this.checkoutPercentage) || other.checkoutPercentage == _this.checkoutPercentage)&&(identical(other.highestCheckout, _this.highestCheckout) || other.highestCheckout == _this.highestCheckout)&&(identical(other.oneEightyTurns, _this.oneEightyTurns) || other.oneEightyTurns == _this.oneEightyTurns)&&(identical(other.sixtyPlusTurns, _this.sixtyPlusTurns) || other.sixtyPlusTurns == _this.sixtyPlusTurns)&&(identical(other.oneHundredPlusTurns, _this.oneHundredPlusTurns) || other.oneHundredPlusTurns == _this.oneHundredPlusTurns)&&(identical(other.oneFortyPlusTurns, _this.oneFortyPlusTurns) || other.oneFortyPlusTurns == _this.oneFortyPlusTurns)&&(identical(other.marksPerRound, _this.marksPerRound) || other.marksPerRound == _this.marksPerRound)&&(identical(other.firstNineMarksPerRound, _this.firstNineMarksPerRound) || other.firstNineMarksPerRound == _this.firstNineMarksPerRound)&&(identical(other.fiveMarkTurns, _this.fiveMarkTurns) || other.fiveMarkTurns == _this.fiveMarkTurns)&&(identical(other.sixMarkTurns, _this.sixMarkTurns) || other.sixMarkTurns == _this.sixMarkTurns)&&(identical(other.sevenMarkTurns, _this.sevenMarkTurns) || other.sevenMarkTurns == _this.sevenMarkTurns)&&(identical(other.eightMarkTurns, _this.eightMarkTurns) || other.eightMarkTurns == _this.eightMarkTurns)&&(identical(other.nineMarkTurns, _this.nineMarkTurns) || other.nineMarkTurns == _this.nineMarkTurns)&&(identical(other.finalScore, _this.finalScore) || other.finalScore == _this.finalScore));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CompetitorStats;
  return Object.hashAll([runtimeType,_this.competitorId,_this.competitorName,const DeepCollectionEquality().hash(_this.byPlayer),_this.threeDartAverage,_this.legsWon,_this.totalDartsThrown,_this.checkoutPercentage,_this.highestCheckout,_this.oneEightyTurns,_this.sixtyPlusTurns,_this.oneHundredPlusTurns,_this.oneFortyPlusTurns,_this.marksPerRound,_this.firstNineMarksPerRound,_this.fiveMarkTurns,_this.sixMarkTurns,_this.sevenMarkTurns,_this.eightMarkTurns,_this.nineMarkTurns,_this.finalScore]);
}

@override
String toString() {
  final _this = this as CompetitorStats;
  return 'CompetitorStats(competitorId: ${_this.competitorId}, competitorName: ${_this.competitorName}, byPlayer: ${_this.byPlayer}, threeDartAverage: ${_this.threeDartAverage}, legsWon: ${_this.legsWon}, totalDartsThrown: ${_this.totalDartsThrown}, checkoutPercentage: ${_this.checkoutPercentage}, highestCheckout: ${_this.highestCheckout}, oneEightyTurns: ${_this.oneEightyTurns}, sixtyPlusTurns: ${_this.sixtyPlusTurns}, oneHundredPlusTurns: ${_this.oneHundredPlusTurns}, oneFortyPlusTurns: ${_this.oneFortyPlusTurns}, marksPerRound: ${_this.marksPerRound}, firstNineMarksPerRound: ${_this.firstNineMarksPerRound}, fiveMarkTurns: ${_this.fiveMarkTurns}, sixMarkTurns: ${_this.sixMarkTurns}, sevenMarkTurns: ${_this.sevenMarkTurns}, eightMarkTurns: ${_this.eightMarkTurns}, nineMarkTurns: ${_this.nineMarkTurns}, finalScore: ${_this.finalScore})';
}


}

/// @nodoc
abstract mixin class $CompetitorStatsCopyWith<$Res>  {
  factory $CompetitorStatsCopyWith(CompetitorStats value, $Res Function(CompetitorStats) _then) = _$CompetitorStatsCopyWithImpl;
@useResult
$Res call({
 String competitorId, String competitorName, List<PlayerTurnStats> byPlayer, double threeDartAverage, int legsWon, int totalDartsThrown, double? checkoutPercentage, int? highestCheckout, int oneEightyTurns, int sixtyPlusTurns, int oneHundredPlusTurns, int oneFortyPlusTurns, double? marksPerRound, double? firstNineMarksPerRound, int fiveMarkTurns, int sixMarkTurns, int sevenMarkTurns, int eightMarkTurns, int nineMarkTurns, int? finalScore
});




}
/// @nodoc
class _$CompetitorStatsCopyWithImpl<$Res>
    implements $CompetitorStatsCopyWith<$Res> {
  _$CompetitorStatsCopyWithImpl(this._self, this._then);

  final CompetitorStats _self;
  final $Res Function(CompetitorStats) _then;

/// Create a copy of CompetitorStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? competitorId = null,Object? competitorName = null,Object? byPlayer = null,Object? threeDartAverage = null,Object? legsWon = null,Object? totalDartsThrown = null,Object? checkoutPercentage = freezed,Object? highestCheckout = freezed,Object? oneEightyTurns = null,Object? sixtyPlusTurns = null,Object? oneHundredPlusTurns = null,Object? oneFortyPlusTurns = null,Object? marksPerRound = freezed,Object? firstNineMarksPerRound = freezed,Object? fiveMarkTurns = null,Object? sixMarkTurns = null,Object? sevenMarkTurns = null,Object? eightMarkTurns = null,Object? nineMarkTurns = null,Object? finalScore = freezed,}) {
  return _then(CompetitorStats(
competitorId: null == competitorId ? _self.competitorId : competitorId // ignore: cast_nullable_to_non_nullable
as String,competitorName: null == competitorName ? _self.competitorName : competitorName // ignore: cast_nullable_to_non_nullable
as String,byPlayer: null == byPlayer ? _self.byPlayer : byPlayer // ignore: cast_nullable_to_non_nullable
as List<PlayerTurnStats>,threeDartAverage: null == threeDartAverage ? _self.threeDartAverage : threeDartAverage // ignore: cast_nullable_to_non_nullable
as double,legsWon: null == legsWon ? _self.legsWon : legsWon // ignore: cast_nullable_to_non_nullable
as int,totalDartsThrown: null == totalDartsThrown ? _self.totalDartsThrown : totalDartsThrown // ignore: cast_nullable_to_non_nullable
as int,checkoutPercentage: freezed == checkoutPercentage ? _self.checkoutPercentage : checkoutPercentage // ignore: cast_nullable_to_non_nullable
as double?,highestCheckout: freezed == highestCheckout ? _self.highestCheckout : highestCheckout // ignore: cast_nullable_to_non_nullable
as int?,oneEightyTurns: null == oneEightyTurns ? _self.oneEightyTurns : oneEightyTurns // ignore: cast_nullable_to_non_nullable
as int,sixtyPlusTurns: null == sixtyPlusTurns ? _self.sixtyPlusTurns : sixtyPlusTurns // ignore: cast_nullable_to_non_nullable
as int,oneHundredPlusTurns: null == oneHundredPlusTurns ? _self.oneHundredPlusTurns : oneHundredPlusTurns // ignore: cast_nullable_to_non_nullable
as int,oneFortyPlusTurns: null == oneFortyPlusTurns ? _self.oneFortyPlusTurns : oneFortyPlusTurns // ignore: cast_nullable_to_non_nullable
as int,marksPerRound: freezed == marksPerRound ? _self.marksPerRound : marksPerRound // ignore: cast_nullable_to_non_nullable
as double?,firstNineMarksPerRound: freezed == firstNineMarksPerRound ? _self.firstNineMarksPerRound : firstNineMarksPerRound // ignore: cast_nullable_to_non_nullable
as double?,fiveMarkTurns: null == fiveMarkTurns ? _self.fiveMarkTurns : fiveMarkTurns // ignore: cast_nullable_to_non_nullable
as int,sixMarkTurns: null == sixMarkTurns ? _self.sixMarkTurns : sixMarkTurns // ignore: cast_nullable_to_non_nullable
as int,sevenMarkTurns: null == sevenMarkTurns ? _self.sevenMarkTurns : sevenMarkTurns // ignore: cast_nullable_to_non_nullable
as int,eightMarkTurns: null == eightMarkTurns ? _self.eightMarkTurns : eightMarkTurns // ignore: cast_nullable_to_non_nullable
as int,nineMarkTurns: null == nineMarkTurns ? _self.nineMarkTurns : nineMarkTurns // ignore: cast_nullable_to_non_nullable
as int,finalScore: freezed == finalScore ? _self.finalScore : finalScore // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [CompetitorStats].
extension CompetitorStatsPatterns on CompetitorStats {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CompetitorStats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CompetitorStats() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CompetitorStats value)  $default,){
final _that = this;
switch (_that) {
case _CompetitorStats():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CompetitorStats value)?  $default,){
final _that = this;
switch (_that) {
case _CompetitorStats() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String competitorId,  String competitorName,  List<PlayerTurnStats> byPlayer,  double threeDartAverage,  int legsWon,  int totalDartsThrown,  double? checkoutPercentage,  int? highestCheckout,  int oneEightyTurns,  int sixtyPlusTurns,  int oneHundredPlusTurns,  int oneFortyPlusTurns,  double? marksPerRound,  double? firstNineMarksPerRound,  int fiveMarkTurns,  int sixMarkTurns,  int sevenMarkTurns,  int eightMarkTurns,  int nineMarkTurns,  int? finalScore)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CompetitorStats() when $default != null:
return $default(_that.competitorId,_that.competitorName,_that.byPlayer,_that.threeDartAverage,_that.legsWon,_that.totalDartsThrown,_that.checkoutPercentage,_that.highestCheckout,_that.oneEightyTurns,_that.sixtyPlusTurns,_that.oneHundredPlusTurns,_that.oneFortyPlusTurns,_that.marksPerRound,_that.firstNineMarksPerRound,_that.fiveMarkTurns,_that.sixMarkTurns,_that.sevenMarkTurns,_that.eightMarkTurns,_that.nineMarkTurns,_that.finalScore);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String competitorId,  String competitorName,  List<PlayerTurnStats> byPlayer,  double threeDartAverage,  int legsWon,  int totalDartsThrown,  double? checkoutPercentage,  int? highestCheckout,  int oneEightyTurns,  int sixtyPlusTurns,  int oneHundredPlusTurns,  int oneFortyPlusTurns,  double? marksPerRound,  double? firstNineMarksPerRound,  int fiveMarkTurns,  int sixMarkTurns,  int sevenMarkTurns,  int eightMarkTurns,  int nineMarkTurns,  int? finalScore)  $default,) {final _that = this;
switch (_that) {
case _CompetitorStats():
return $default(_that.competitorId,_that.competitorName,_that.byPlayer,_that.threeDartAverage,_that.legsWon,_that.totalDartsThrown,_that.checkoutPercentage,_that.highestCheckout,_that.oneEightyTurns,_that.sixtyPlusTurns,_that.oneHundredPlusTurns,_that.oneFortyPlusTurns,_that.marksPerRound,_that.firstNineMarksPerRound,_that.fiveMarkTurns,_that.sixMarkTurns,_that.sevenMarkTurns,_that.eightMarkTurns,_that.nineMarkTurns,_that.finalScore);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String competitorId,  String competitorName,  List<PlayerTurnStats> byPlayer,  double threeDartAverage,  int legsWon,  int totalDartsThrown,  double? checkoutPercentage,  int? highestCheckout,  int oneEightyTurns,  int sixtyPlusTurns,  int oneHundredPlusTurns,  int oneFortyPlusTurns,  double? marksPerRound,  double? firstNineMarksPerRound,  int fiveMarkTurns,  int sixMarkTurns,  int sevenMarkTurns,  int eightMarkTurns,  int nineMarkTurns,  int? finalScore)?  $default,) {final _that = this;
switch (_that) {
case _CompetitorStats() when $default != null:
return $default(_that.competitorId,_that.competitorName,_that.byPlayer,_that.threeDartAverage,_that.legsWon,_that.totalDartsThrown,_that.checkoutPercentage,_that.highestCheckout,_that.oneEightyTurns,_that.sixtyPlusTurns,_that.oneHundredPlusTurns,_that.oneFortyPlusTurns,_that.marksPerRound,_that.firstNineMarksPerRound,_that.fiveMarkTurns,_that.sixMarkTurns,_that.sevenMarkTurns,_that.eightMarkTurns,_that.nineMarkTurns,_that.finalScore);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CompetitorStats implements CompetitorStats {
  const _CompetitorStats({required this.competitorId, required this.competitorName, required  List<PlayerTurnStats> byPlayer, required this.threeDartAverage, required this.legsWon, required this.totalDartsThrown, this.checkoutPercentage, this.highestCheckout, this.oneEightyTurns = 0, this.sixtyPlusTurns = 0, this.oneHundredPlusTurns = 0, this.oneFortyPlusTurns = 0, this.marksPerRound, this.firstNineMarksPerRound, this.fiveMarkTurns = 0, this.sixMarkTurns = 0, this.sevenMarkTurns = 0, this.eightMarkTurns = 0, this.nineMarkTurns = 0, this.finalScore}): _byPlayer = byPlayer;
  factory _CompetitorStats.fromJson(Map<String, dynamic> json) => _$CompetitorStatsFromJson(json);

@override final  String competitorId;
@override final  String competitorName;
 final  List<PlayerTurnStats> _byPlayer;
@override List<PlayerTurnStats> get byPlayer {
  if (_byPlayer is EqualUnmodifiableListView) return _byPlayer;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_byPlayer);
}

@override final  double threeDartAverage;
@override final  int legsWon;
@override final  int totalDartsThrown;
@override final  double? checkoutPercentage;
@override final  int? highestCheckout;
@override@JsonKey() final  int oneEightyTurns;
@override@JsonKey() final  int sixtyPlusTurns;
@override@JsonKey() final  int oneHundredPlusTurns;
@override@JsonKey() final  int oneFortyPlusTurns;
@override final  double? marksPerRound;
@override final  double? firstNineMarksPerRound;
@override@JsonKey() final  int fiveMarkTurns;
@override@JsonKey() final  int sixMarkTurns;
@override@JsonKey() final  int sevenMarkTurns;
@override@JsonKey() final  int eightMarkTurns;
@override@JsonKey() final  int nineMarkTurns;
@override final  int? finalScore;

/// Create a copy of CompetitorStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CompetitorStatsCopyWith<_CompetitorStats> get copyWith => __$CompetitorStatsCopyWithImpl<_CompetitorStats>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CompetitorStatsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CompetitorStats&&(identical(other.competitorId, competitorId) || other.competitorId == competitorId)&&(identical(other.competitorName, competitorName) || other.competitorName == competitorName)&&const DeepCollectionEquality().equals(other.byPlayer, _byPlayer)&&(identical(other.threeDartAverage, threeDartAverage) || other.threeDartAverage == threeDartAverage)&&(identical(other.legsWon, legsWon) || other.legsWon == legsWon)&&(identical(other.totalDartsThrown, totalDartsThrown) || other.totalDartsThrown == totalDartsThrown)&&(identical(other.checkoutPercentage, checkoutPercentage) || other.checkoutPercentage == checkoutPercentage)&&(identical(other.highestCheckout, highestCheckout) || other.highestCheckout == highestCheckout)&&(identical(other.oneEightyTurns, oneEightyTurns) || other.oneEightyTurns == oneEightyTurns)&&(identical(other.sixtyPlusTurns, sixtyPlusTurns) || other.sixtyPlusTurns == sixtyPlusTurns)&&(identical(other.oneHundredPlusTurns, oneHundredPlusTurns) || other.oneHundredPlusTurns == oneHundredPlusTurns)&&(identical(other.oneFortyPlusTurns, oneFortyPlusTurns) || other.oneFortyPlusTurns == oneFortyPlusTurns)&&(identical(other.marksPerRound, marksPerRound) || other.marksPerRound == marksPerRound)&&(identical(other.firstNineMarksPerRound, firstNineMarksPerRound) || other.firstNineMarksPerRound == firstNineMarksPerRound)&&(identical(other.fiveMarkTurns, fiveMarkTurns) || other.fiveMarkTurns == fiveMarkTurns)&&(identical(other.sixMarkTurns, sixMarkTurns) || other.sixMarkTurns == sixMarkTurns)&&(identical(other.sevenMarkTurns, sevenMarkTurns) || other.sevenMarkTurns == sevenMarkTurns)&&(identical(other.eightMarkTurns, eightMarkTurns) || other.eightMarkTurns == eightMarkTurns)&&(identical(other.nineMarkTurns, nineMarkTurns) || other.nineMarkTurns == nineMarkTurns)&&(identical(other.finalScore, finalScore) || other.finalScore == finalScore));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,competitorId,competitorName,const DeepCollectionEquality().hash(_byPlayer),threeDartAverage,legsWon,totalDartsThrown,checkoutPercentage,highestCheckout,oneEightyTurns,sixtyPlusTurns,oneHundredPlusTurns,oneFortyPlusTurns,marksPerRound,firstNineMarksPerRound,fiveMarkTurns,sixMarkTurns,sevenMarkTurns,eightMarkTurns,nineMarkTurns,finalScore]);
}

@override
String toString() {
    return 'CompetitorStats(competitorId: $competitorId, competitorName: $competitorName, byPlayer: $byPlayer, threeDartAverage: $threeDartAverage, legsWon: $legsWon, totalDartsThrown: $totalDartsThrown, checkoutPercentage: $checkoutPercentage, highestCheckout: $highestCheckout, oneEightyTurns: $oneEightyTurns, sixtyPlusTurns: $sixtyPlusTurns, oneHundredPlusTurns: $oneHundredPlusTurns, oneFortyPlusTurns: $oneFortyPlusTurns, marksPerRound: $marksPerRound, firstNineMarksPerRound: $firstNineMarksPerRound, fiveMarkTurns: $fiveMarkTurns, sixMarkTurns: $sixMarkTurns, sevenMarkTurns: $sevenMarkTurns, eightMarkTurns: $eightMarkTurns, nineMarkTurns: $nineMarkTurns, finalScore: $finalScore)';
}


}

/// @nodoc
abstract mixin class _$CompetitorStatsCopyWith<$Res> implements $CompetitorStatsCopyWith<$Res> {
  factory _$CompetitorStatsCopyWith(_CompetitorStats value, $Res Function(_CompetitorStats) _then) = __$CompetitorStatsCopyWithImpl;
@override @useResult
$Res call({
 String competitorId, String competitorName, List<PlayerTurnStats> byPlayer, double threeDartAverage, int legsWon, int totalDartsThrown, double? checkoutPercentage, int? highestCheckout, int oneEightyTurns, int sixtyPlusTurns, int oneHundredPlusTurns, int oneFortyPlusTurns, double? marksPerRound, double? firstNineMarksPerRound, int fiveMarkTurns, int sixMarkTurns, int sevenMarkTurns, int eightMarkTurns, int nineMarkTurns, int? finalScore
});




}
/// @nodoc
class __$CompetitorStatsCopyWithImpl<$Res>
    implements _$CompetitorStatsCopyWith<$Res> {
  __$CompetitorStatsCopyWithImpl(this._self, this._then);

  final _CompetitorStats _self;
  final $Res Function(_CompetitorStats) _then;

/// Create a copy of CompetitorStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? competitorId = null,Object? competitorName = null,Object? byPlayer = null,Object? threeDartAverage = null,Object? legsWon = null,Object? totalDartsThrown = null,Object? checkoutPercentage = freezed,Object? highestCheckout = freezed,Object? oneEightyTurns = null,Object? sixtyPlusTurns = null,Object? oneHundredPlusTurns = null,Object? oneFortyPlusTurns = null,Object? marksPerRound = freezed,Object? firstNineMarksPerRound = freezed,Object? fiveMarkTurns = null,Object? sixMarkTurns = null,Object? sevenMarkTurns = null,Object? eightMarkTurns = null,Object? nineMarkTurns = null,Object? finalScore = freezed,}) {
  return _then(_CompetitorStats(
competitorId: null == competitorId ? _self.competitorId : competitorId // ignore: cast_nullable_to_non_nullable
as String,competitorName: null == competitorName ? _self.competitorName : competitorName // ignore: cast_nullable_to_non_nullable
as String,byPlayer: null == byPlayer ? _self._byPlayer : byPlayer // ignore: cast_nullable_to_non_nullable
as List<PlayerTurnStats>,threeDartAverage: null == threeDartAverage ? _self.threeDartAverage : threeDartAverage // ignore: cast_nullable_to_non_nullable
as double,legsWon: null == legsWon ? _self.legsWon : legsWon // ignore: cast_nullable_to_non_nullable
as int,totalDartsThrown: null == totalDartsThrown ? _self.totalDartsThrown : totalDartsThrown // ignore: cast_nullable_to_non_nullable
as int,checkoutPercentage: freezed == checkoutPercentage ? _self.checkoutPercentage : checkoutPercentage // ignore: cast_nullable_to_non_nullable
as double?,highestCheckout: freezed == highestCheckout ? _self.highestCheckout : highestCheckout // ignore: cast_nullable_to_non_nullable
as int?,oneEightyTurns: null == oneEightyTurns ? _self.oneEightyTurns : oneEightyTurns // ignore: cast_nullable_to_non_nullable
as int,sixtyPlusTurns: null == sixtyPlusTurns ? _self.sixtyPlusTurns : sixtyPlusTurns // ignore: cast_nullable_to_non_nullable
as int,oneHundredPlusTurns: null == oneHundredPlusTurns ? _self.oneHundredPlusTurns : oneHundredPlusTurns // ignore: cast_nullable_to_non_nullable
as int,oneFortyPlusTurns: null == oneFortyPlusTurns ? _self.oneFortyPlusTurns : oneFortyPlusTurns // ignore: cast_nullable_to_non_nullable
as int,marksPerRound: freezed == marksPerRound ? _self.marksPerRound : marksPerRound // ignore: cast_nullable_to_non_nullable
as double?,firstNineMarksPerRound: freezed == firstNineMarksPerRound ? _self.firstNineMarksPerRound : firstNineMarksPerRound // ignore: cast_nullable_to_non_nullable
as double?,fiveMarkTurns: null == fiveMarkTurns ? _self.fiveMarkTurns : fiveMarkTurns // ignore: cast_nullable_to_non_nullable
as int,sixMarkTurns: null == sixMarkTurns ? _self.sixMarkTurns : sixMarkTurns // ignore: cast_nullable_to_non_nullable
as int,sevenMarkTurns: null == sevenMarkTurns ? _self.sevenMarkTurns : sevenMarkTurns // ignore: cast_nullable_to_non_nullable
as int,eightMarkTurns: null == eightMarkTurns ? _self.eightMarkTurns : eightMarkTurns // ignore: cast_nullable_to_non_nullable
as int,nineMarkTurns: null == nineMarkTurns ? _self.nineMarkTurns : nineMarkTurns // ignore: cast_nullable_to_non_nullable
as int,finalScore: freezed == finalScore ? _self.finalScore : finalScore // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$PlayerTurnStats {

 String get playerId; double get threeDartAverage; int get dartsThrown;
/// Create a copy of PlayerTurnStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlayerTurnStatsCopyWith<PlayerTurnStats> get copyWith => _$PlayerTurnStatsCopyWithImpl<PlayerTurnStats>(this as PlayerTurnStats, _$identity);

  /// Serializes this PlayerTurnStats to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PlayerTurnStats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PlayerTurnStats&&(identical(other.playerId, _this.playerId) || other.playerId == _this.playerId)&&(identical(other.threeDartAverage, _this.threeDartAverage) || other.threeDartAverage == _this.threeDartAverage)&&(identical(other.dartsThrown, _this.dartsThrown) || other.dartsThrown == _this.dartsThrown));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PlayerTurnStats;
  return Object.hash(runtimeType,_this.playerId,_this.threeDartAverage,_this.dartsThrown);
}

@override
String toString() {
  final _this = this as PlayerTurnStats;
  return 'PlayerTurnStats(playerId: ${_this.playerId}, threeDartAverage: ${_this.threeDartAverage}, dartsThrown: ${_this.dartsThrown})';
}


}

/// @nodoc
abstract mixin class $PlayerTurnStatsCopyWith<$Res>  {
  factory $PlayerTurnStatsCopyWith(PlayerTurnStats value, $Res Function(PlayerTurnStats) _then) = _$PlayerTurnStatsCopyWithImpl;
@useResult
$Res call({
 String playerId, double threeDartAverage, int dartsThrown
});




}
/// @nodoc
class _$PlayerTurnStatsCopyWithImpl<$Res>
    implements $PlayerTurnStatsCopyWith<$Res> {
  _$PlayerTurnStatsCopyWithImpl(this._self, this._then);

  final PlayerTurnStats _self;
  final $Res Function(PlayerTurnStats) _then;

/// Create a copy of PlayerTurnStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? playerId = null,Object? threeDartAverage = null,Object? dartsThrown = null,}) {
  return _then(PlayerTurnStats(
playerId: null == playerId ? _self.playerId : playerId // ignore: cast_nullable_to_non_nullable
as String,threeDartAverage: null == threeDartAverage ? _self.threeDartAverage : threeDartAverage // ignore: cast_nullable_to_non_nullable
as double,dartsThrown: null == dartsThrown ? _self.dartsThrown : dartsThrown // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [PlayerTurnStats].
extension PlayerTurnStatsPatterns on PlayerTurnStats {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PlayerTurnStats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PlayerTurnStats() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PlayerTurnStats value)  $default,){
final _that = this;
switch (_that) {
case _PlayerTurnStats():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PlayerTurnStats value)?  $default,){
final _that = this;
switch (_that) {
case _PlayerTurnStats() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String playerId,  double threeDartAverage,  int dartsThrown)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PlayerTurnStats() when $default != null:
return $default(_that.playerId,_that.threeDartAverage,_that.dartsThrown);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String playerId,  double threeDartAverage,  int dartsThrown)  $default,) {final _that = this;
switch (_that) {
case _PlayerTurnStats():
return $default(_that.playerId,_that.threeDartAverage,_that.dartsThrown);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String playerId,  double threeDartAverage,  int dartsThrown)?  $default,) {final _that = this;
switch (_that) {
case _PlayerTurnStats() when $default != null:
return $default(_that.playerId,_that.threeDartAverage,_that.dartsThrown);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PlayerTurnStats implements PlayerTurnStats {
  const _PlayerTurnStats({required this.playerId, required this.threeDartAverage, required this.dartsThrown});
  factory _PlayerTurnStats.fromJson(Map<String, dynamic> json) => _$PlayerTurnStatsFromJson(json);

@override final  String playerId;
@override final  double threeDartAverage;
@override final  int dartsThrown;

/// Create a copy of PlayerTurnStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PlayerTurnStatsCopyWith<_PlayerTurnStats> get copyWith => __$PlayerTurnStatsCopyWithImpl<_PlayerTurnStats>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PlayerTurnStatsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PlayerTurnStats&&(identical(other.playerId, playerId) || other.playerId == playerId)&&(identical(other.threeDartAverage, threeDartAverage) || other.threeDartAverage == threeDartAverage)&&(identical(other.dartsThrown, dartsThrown) || other.dartsThrown == dartsThrown));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,playerId,threeDartAverage,dartsThrown);
}

@override
String toString() {
    return 'PlayerTurnStats(playerId: $playerId, threeDartAverage: $threeDartAverage, dartsThrown: $dartsThrown)';
}


}

/// @nodoc
abstract mixin class _$PlayerTurnStatsCopyWith<$Res> implements $PlayerTurnStatsCopyWith<$Res> {
  factory _$PlayerTurnStatsCopyWith(_PlayerTurnStats value, $Res Function(_PlayerTurnStats) _then) = __$PlayerTurnStatsCopyWithImpl;
@override @useResult
$Res call({
 String playerId, double threeDartAverage, int dartsThrown
});




}
/// @nodoc
class __$PlayerTurnStatsCopyWithImpl<$Res>
    implements _$PlayerTurnStatsCopyWith<$Res> {
  __$PlayerTurnStatsCopyWithImpl(this._self, this._then);

  final _PlayerTurnStats _self;
  final $Res Function(_PlayerTurnStats) _then;

/// Create a copy of PlayerTurnStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? playerId = null,Object? threeDartAverage = null,Object? dartsThrown = null,}) {
  return _then(_PlayerTurnStats(
playerId: null == playerId ? _self.playerId : playerId // ignore: cast_nullable_to_non_nullable
as String,threeDartAverage: null == threeDartAverage ? _self.threeDartAverage : threeDartAverage // ignore: cast_nullable_to_non_nullable
as double,dartsThrown: null == dartsThrown ? _self.dartsThrown : dartsThrown // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
