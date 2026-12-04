library;

import 'dart:js_interop';

/// 浏览器 `localStorage` 的最小封装（不引入 package:web 依赖）。
@JS('localStorage')
external _LocalStorage get _storage;

extension type _LocalStorage._(JSObject _) implements JSObject {
  external int get length;

  external String? key(int index);

  external String? getItem(String key);

  external void setItem(String key, String value);

  external void removeItem(String key);
}

bool get hasPersistentStore => true;

Map<String, String> loadAll(String prefix) {
  final out = <String, String>{};
  try {
    final n = _storage.length;
    for (var i = 0; i < n; i++) {
      final k = _storage.key(i);
      if (k == null || !k.startsWith(prefix)) continue;
      final v = _storage.getItem(k);
      if (v != null) out[k] = v;
    }
  } catch (_) {
    // 隐私模式 / 配额满：退化成内存存储
  }
  return out;
}

void storeValue(String key, String value) {
  try {
    _storage.setItem(key, value);
  } catch (_) {
    // 写满或隐私模式：本次不持久化，不影响使用
  }
}

void removeValue(String key) {
  try {
    _storage.removeItem(key);
  } catch (_) {}
}
