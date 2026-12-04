library;

/// 手机端不额外持久化（数据在文件系统）。
bool get hasPersistentStore => false;

Map<String, String> loadAll(String prefix) => const {};

void storeValue(String key, String value) {}

void removeValue(String key) {}
