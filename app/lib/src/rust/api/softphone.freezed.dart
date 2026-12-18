// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'softphone.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SipEvent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'SipEvent()';
}


}

/// @nodoc
class $SipEventCopyWith<$Res>  {
$SipEventCopyWith(SipEvent _, $Res Function(SipEvent) __);
}


/// Adds pattern-matching-related methods to [SipEvent].
extension SipEventPatterns on SipEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SipEvent_Registration value)?  registration,TResult Function( SipEvent_IncomingCall value)?  incomingCall,TResult Function( SipEvent_CallState value)?  callState,TResult Function( SipEvent_CallMedia value)?  callMedia,TResult Function( SipEvent_Transport value)?  transport,TResult Function( SipEvent_Log value)?  log,TResult Function( SipEvent_TransferFailed value)?  transferFailed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SipEvent_Registration() when registration != null:
return registration(_that);case SipEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that);case SipEvent_CallState() when callState != null:
return callState(_that);case SipEvent_CallMedia() when callMedia != null:
return callMedia(_that);case SipEvent_Transport() when transport != null:
return transport(_that);case SipEvent_Log() when log != null:
return log(_that);case SipEvent_TransferFailed() when transferFailed != null:
return transferFailed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SipEvent_Registration value)  registration,required TResult Function( SipEvent_IncomingCall value)  incomingCall,required TResult Function( SipEvent_CallState value)  callState,required TResult Function( SipEvent_CallMedia value)  callMedia,required TResult Function( SipEvent_Transport value)  transport,required TResult Function( SipEvent_Log value)  log,required TResult Function( SipEvent_TransferFailed value)  transferFailed,}){
final _that = this;
switch (_that) {
case SipEvent_Registration():
return registration(_that);case SipEvent_IncomingCall():
return incomingCall(_that);case SipEvent_CallState():
return callState(_that);case SipEvent_CallMedia():
return callMedia(_that);case SipEvent_Transport():
return transport(_that);case SipEvent_Log():
return log(_that);case SipEvent_TransferFailed():
return transferFailed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SipEvent_Registration value)?  registration,TResult? Function( SipEvent_IncomingCall value)?  incomingCall,TResult? Function( SipEvent_CallState value)?  callState,TResult? Function( SipEvent_CallMedia value)?  callMedia,TResult? Function( SipEvent_Transport value)?  transport,TResult? Function( SipEvent_Log value)?  log,TResult? Function( SipEvent_TransferFailed value)?  transferFailed,}){
final _that = this;
switch (_that) {
case SipEvent_Registration() when registration != null:
return registration(_that);case SipEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that);case SipEvent_CallState() when callState != null:
return callState(_that);case SipEvent_CallMedia() when callMedia != null:
return callMedia(_that);case SipEvent_Transport() when transport != null:
return transport(_that);case SipEvent_Log() when log != null:
return log(_that);case SipEvent_TransferFailed() when transferFailed != null:
return transferFailed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int accountId,  RegState state,  int code,  String reason)?  registration,TResult Function( int accountId,  int callId,  String remote,  String remoteName)?  incomingCall,TResult Function( int callId,  CallStatus state,  int code,  String reason)?  callState,TResult Function( int callId,  MediaStatus state,  bool secure)?  callMedia,TResult Function( bool connected,  String host,  String? tlsError)?  transport,TResult Function( int level,  String message)?  log,TResult Function( int callId,  int code,  String reason)?  transferFailed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SipEvent_Registration() when registration != null:
return registration(_that.accountId,_that.state,_that.code,_that.reason);case SipEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that.accountId,_that.callId,_that.remote,_that.remoteName);case SipEvent_CallState() when callState != null:
return callState(_that.callId,_that.state,_that.code,_that.reason);case SipEvent_CallMedia() when callMedia != null:
return callMedia(_that.callId,_that.state,_that.secure);case SipEvent_Transport() when transport != null:
return transport(_that.connected,_that.host,_that.tlsError);case SipEvent_Log() when log != null:
return log(_that.level,_that.message);case SipEvent_TransferFailed() when transferFailed != null:
return transferFailed(_that.callId,_that.code,_that.reason);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int accountId,  RegState state,  int code,  String reason)  registration,required TResult Function( int accountId,  int callId,  String remote,  String remoteName)  incomingCall,required TResult Function( int callId,  CallStatus state,  int code,  String reason)  callState,required TResult Function( int callId,  MediaStatus state,  bool secure)  callMedia,required TResult Function( bool connected,  String host,  String? tlsError)  transport,required TResult Function( int level,  String message)  log,required TResult Function( int callId,  int code,  String reason)  transferFailed,}) {final _that = this;
switch (_that) {
case SipEvent_Registration():
return registration(_that.accountId,_that.state,_that.code,_that.reason);case SipEvent_IncomingCall():
return incomingCall(_that.accountId,_that.callId,_that.remote,_that.remoteName);case SipEvent_CallState():
return callState(_that.callId,_that.state,_that.code,_that.reason);case SipEvent_CallMedia():
return callMedia(_that.callId,_that.state,_that.secure);case SipEvent_Transport():
return transport(_that.connected,_that.host,_that.tlsError);case SipEvent_Log():
return log(_that.level,_that.message);case SipEvent_TransferFailed():
return transferFailed(_that.callId,_that.code,_that.reason);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int accountId,  RegState state,  int code,  String reason)?  registration,TResult? Function( int accountId,  int callId,  String remote,  String remoteName)?  incomingCall,TResult? Function( int callId,  CallStatus state,  int code,  String reason)?  callState,TResult? Function( int callId,  MediaStatus state,  bool secure)?  callMedia,TResult? Function( bool connected,  String host,  String? tlsError)?  transport,TResult? Function( int level,  String message)?  log,TResult? Function( int callId,  int code,  String reason)?  transferFailed,}) {final _that = this;
switch (_that) {
case SipEvent_Registration() when registration != null:
return registration(_that.accountId,_that.state,_that.code,_that.reason);case SipEvent_IncomingCall() when incomingCall != null:
return incomingCall(_that.accountId,_that.callId,_that.remote,_that.remoteName);case SipEvent_CallState() when callState != null:
return callState(_that.callId,_that.state,_that.code,_that.reason);case SipEvent_CallMedia() when callMedia != null:
return callMedia(_that.callId,_that.state,_that.secure);case SipEvent_Transport() when transport != null:
return transport(_that.connected,_that.host,_that.tlsError);case SipEvent_Log() when log != null:
return log(_that.level,_that.message);case SipEvent_TransferFailed() when transferFailed != null:
return transferFailed(_that.callId,_that.code,_that.reason);case _:
  return null;

}
}

}

/// @nodoc


class SipEvent_Registration extends SipEvent {
  const SipEvent_Registration({required this.accountId, required this.state, required this.code, required this.reason}): super._();
  

 final  int accountId;
 final  RegState state;
 final  int code;
 final  String reason;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_RegistrationCopyWith<SipEvent_Registration> get copyWith => _$SipEvent_RegistrationCopyWithImpl<SipEvent_Registration>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_Registration&&(identical(other.accountId, accountId) || other.accountId == accountId)&&(identical(other.state, state) || other.state == state)&&(identical(other.code, code) || other.code == code)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,accountId,state,code,reason);
}

@override
String toString() {
    return 'SipEvent.registration(accountId: $accountId, state: $state, code: $code, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $SipEvent_RegistrationCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_RegistrationCopyWith(SipEvent_Registration value, $Res Function(SipEvent_Registration) _then) = _$SipEvent_RegistrationCopyWithImpl;
@useResult
$Res call({
 int accountId, RegState state, int code, String reason
});




}
/// @nodoc
class _$SipEvent_RegistrationCopyWithImpl<$Res>
    implements $SipEvent_RegistrationCopyWith<$Res> {
  _$SipEvent_RegistrationCopyWithImpl(this._self, this._then);

  final SipEvent_Registration _self;
  final $Res Function(SipEvent_Registration) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? accountId = null,Object? state = null,Object? code = null,Object? reason = null,}) {
  return _then(SipEvent_Registration(
accountId: null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as int,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as RegState,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as int,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SipEvent_IncomingCall extends SipEvent {
  const SipEvent_IncomingCall({required this.accountId, required this.callId, required this.remote, required this.remoteName}): super._();
  

 final  int accountId;
 final  int callId;
 final  String remote;
 final  String remoteName;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_IncomingCallCopyWith<SipEvent_IncomingCall> get copyWith => _$SipEvent_IncomingCallCopyWithImpl<SipEvent_IncomingCall>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_IncomingCall&&(identical(other.accountId, accountId) || other.accountId == accountId)&&(identical(other.callId, callId) || other.callId == callId)&&(identical(other.remote, remote) || other.remote == remote)&&(identical(other.remoteName, remoteName) || other.remoteName == remoteName));
}


@override
int get hashCode {
    return Object.hash(runtimeType,accountId,callId,remote,remoteName);
}

@override
String toString() {
    return 'SipEvent.incomingCall(accountId: $accountId, callId: $callId, remote: $remote, remoteName: $remoteName)';
}


}

/// @nodoc
abstract mixin class $SipEvent_IncomingCallCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_IncomingCallCopyWith(SipEvent_IncomingCall value, $Res Function(SipEvent_IncomingCall) _then) = _$SipEvent_IncomingCallCopyWithImpl;
@useResult
$Res call({
 int accountId, int callId, String remote, String remoteName
});




}
/// @nodoc
class _$SipEvent_IncomingCallCopyWithImpl<$Res>
    implements $SipEvent_IncomingCallCopyWith<$Res> {
  _$SipEvent_IncomingCallCopyWithImpl(this._self, this._then);

  final SipEvent_IncomingCall _self;
  final $Res Function(SipEvent_IncomingCall) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? accountId = null,Object? callId = null,Object? remote = null,Object? remoteName = null,}) {
  return _then(SipEvent_IncomingCall(
accountId: null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as int,callId: null == callId ? _self.callId : callId // ignore: cast_nullable_to_non_nullable
as int,remote: null == remote ? _self.remote : remote // ignore: cast_nullable_to_non_nullable
as String,remoteName: null == remoteName ? _self.remoteName : remoteName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SipEvent_CallState extends SipEvent {
  const SipEvent_CallState({required this.callId, required this.state, required this.code, required this.reason}): super._();
  

 final  int callId;
 final  CallStatus state;
 final  int code;
 final  String reason;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_CallStateCopyWith<SipEvent_CallState> get copyWith => _$SipEvent_CallStateCopyWithImpl<SipEvent_CallState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_CallState&&(identical(other.callId, callId) || other.callId == callId)&&(identical(other.state, state) || other.state == state)&&(identical(other.code, code) || other.code == code)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,callId,state,code,reason);
}

@override
String toString() {
    return 'SipEvent.callState(callId: $callId, state: $state, code: $code, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $SipEvent_CallStateCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_CallStateCopyWith(SipEvent_CallState value, $Res Function(SipEvent_CallState) _then) = _$SipEvent_CallStateCopyWithImpl;
@useResult
$Res call({
 int callId, CallStatus state, int code, String reason
});




}
/// @nodoc
class _$SipEvent_CallStateCopyWithImpl<$Res>
    implements $SipEvent_CallStateCopyWith<$Res> {
  _$SipEvent_CallStateCopyWithImpl(this._self, this._then);

  final SipEvent_CallState _self;
  final $Res Function(SipEvent_CallState) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? callId = null,Object? state = null,Object? code = null,Object? reason = null,}) {
  return _then(SipEvent_CallState(
callId: null == callId ? _self.callId : callId // ignore: cast_nullable_to_non_nullable
as int,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as CallStatus,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as int,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SipEvent_CallMedia extends SipEvent {
  const SipEvent_CallMedia({required this.callId, required this.state, required this.secure}): super._();
  

 final  int callId;
 final  MediaStatus state;
 final  bool secure;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_CallMediaCopyWith<SipEvent_CallMedia> get copyWith => _$SipEvent_CallMediaCopyWithImpl<SipEvent_CallMedia>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_CallMedia&&(identical(other.callId, callId) || other.callId == callId)&&(identical(other.state, state) || other.state == state)&&(identical(other.secure, secure) || other.secure == secure));
}


@override
int get hashCode {
    return Object.hash(runtimeType,callId,state,secure);
}

@override
String toString() {
    return 'SipEvent.callMedia(callId: $callId, state: $state, secure: $secure)';
}


}

/// @nodoc
abstract mixin class $SipEvent_CallMediaCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_CallMediaCopyWith(SipEvent_CallMedia value, $Res Function(SipEvent_CallMedia) _then) = _$SipEvent_CallMediaCopyWithImpl;
@useResult
$Res call({
 int callId, MediaStatus state, bool secure
});




}
/// @nodoc
class _$SipEvent_CallMediaCopyWithImpl<$Res>
    implements $SipEvent_CallMediaCopyWith<$Res> {
  _$SipEvent_CallMediaCopyWithImpl(this._self, this._then);

  final SipEvent_CallMedia _self;
  final $Res Function(SipEvent_CallMedia) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? callId = null,Object? state = null,Object? secure = null,}) {
  return _then(SipEvent_CallMedia(
callId: null == callId ? _self.callId : callId // ignore: cast_nullable_to_non_nullable
as int,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as MediaStatus,secure: null == secure ? _self.secure : secure // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class SipEvent_Transport extends SipEvent {
  const SipEvent_Transport({required this.connected, required this.host, this.tlsError}): super._();
  

 final  bool connected;
 final  String host;
 final  String? tlsError;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_TransportCopyWith<SipEvent_Transport> get copyWith => _$SipEvent_TransportCopyWithImpl<SipEvent_Transport>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_Transport&&(identical(other.connected, connected) || other.connected == connected)&&(identical(other.host, host) || other.host == host)&&(identical(other.tlsError, tlsError) || other.tlsError == tlsError));
}


@override
int get hashCode {
    return Object.hash(runtimeType,connected,host,tlsError);
}

@override
String toString() {
    return 'SipEvent.transport(connected: $connected, host: $host, tlsError: $tlsError)';
}


}

/// @nodoc
abstract mixin class $SipEvent_TransportCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_TransportCopyWith(SipEvent_Transport value, $Res Function(SipEvent_Transport) _then) = _$SipEvent_TransportCopyWithImpl;
@useResult
$Res call({
 bool connected, String host, String? tlsError
});




}
/// @nodoc
class _$SipEvent_TransportCopyWithImpl<$Res>
    implements $SipEvent_TransportCopyWith<$Res> {
  _$SipEvent_TransportCopyWithImpl(this._self, this._then);

  final SipEvent_Transport _self;
  final $Res Function(SipEvent_Transport) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? connected = null,Object? host = null,Object? tlsError = freezed,}) {
  return _then(SipEvent_Transport(
connected: null == connected ? _self.connected : connected // ignore: cast_nullable_to_non_nullable
as bool,host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String,tlsError: freezed == tlsError ? _self.tlsError : tlsError // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class SipEvent_Log extends SipEvent {
  const SipEvent_Log({required this.level, required this.message}): super._();
  

 final  int level;
 final  String message;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_LogCopyWith<SipEvent_Log> get copyWith => _$SipEvent_LogCopyWithImpl<SipEvent_Log>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_Log&&(identical(other.level, level) || other.level == level)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,level,message);
}

@override
String toString() {
    return 'SipEvent.log(level: $level, message: $message)';
}


}

/// @nodoc
abstract mixin class $SipEvent_LogCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_LogCopyWith(SipEvent_Log value, $Res Function(SipEvent_Log) _then) = _$SipEvent_LogCopyWithImpl;
@useResult
$Res call({
 int level, String message
});




}
/// @nodoc
class _$SipEvent_LogCopyWithImpl<$Res>
    implements $SipEvent_LogCopyWith<$Res> {
  _$SipEvent_LogCopyWithImpl(this._self, this._then);

  final SipEvent_Log _self;
  final $Res Function(SipEvent_Log) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? level = null,Object? message = null,}) {
  return _then(SipEvent_Log(
level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class SipEvent_TransferFailed extends SipEvent {
  const SipEvent_TransferFailed({required this.callId, required this.code, required this.reason}): super._();
  

 final  int callId;
 final  int code;
 final  String reason;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SipEvent_TransferFailedCopyWith<SipEvent_TransferFailed> get copyWith => _$SipEvent_TransferFailedCopyWithImpl<SipEvent_TransferFailed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SipEvent_TransferFailed&&(identical(other.callId, callId) || other.callId == callId)&&(identical(other.code, code) || other.code == code)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,callId,code,reason);
}

@override
String toString() {
    return 'SipEvent.transferFailed(callId: $callId, code: $code, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $SipEvent_TransferFailedCopyWith<$Res> implements $SipEventCopyWith<$Res> {
  factory $SipEvent_TransferFailedCopyWith(SipEvent_TransferFailed value, $Res Function(SipEvent_TransferFailed) _then) = _$SipEvent_TransferFailedCopyWithImpl;
@useResult
$Res call({
 int callId, int code, String reason
});




}
/// @nodoc
class _$SipEvent_TransferFailedCopyWithImpl<$Res>
    implements $SipEvent_TransferFailedCopyWith<$Res> {
  _$SipEvent_TransferFailedCopyWithImpl(this._self, this._then);

  final SipEvent_TransferFailed _self;
  final $Res Function(SipEvent_TransferFailed) _then;

/// Create a copy of SipEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? callId = null,Object? code = null,Object? reason = null,}) {
  return _then(SipEvent_TransferFailed(
callId: null == callId ? _self.callId : callId // ignore: cast_nullable_to_non_nullable
as int,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as int,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
