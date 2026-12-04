import 'package:flutter/foundation.dart';

/// Gia tri so sanh duoc (theo tung phan tu) de dung voi `context.select`:
/// widget chi rebuild khi CHINH phan du lieu no dung thay doi, thay vi moi
/// lan store notify.
///
/// Cac store chi thay object data khi tai thanh cong, nen so sanh tung phan
/// tu (data / loi / dang tai) la du biet co gi doi.
@immutable
class ListSnapshot {
  final List<Object?> _parts;

  const ListSnapshot(this._parts);

  @override
  bool operator ==(Object other) =>
      other is ListSnapshot && listEquals(other._parts, _parts);

  @override
  int get hashCode => Object.hashAll(_parts);
}
