/// NoteCode 核心逻辑库入口。
///
/// 纯 Dart 实现，不依赖 Flutter，供 Flutter App 复用。
/// 导出各模块的公开 API。
library;

export 'src/fusion/fusion_format.dart';
export 'src/fsrs/fsrs.dart';
export 'src/fsrs/card_index.dart';
export 'src/fsrs/card_service.dart';
export 'src/fsrs/card_query.dart';
export 'src/markdown/media_ops.dart';
export 'src/markdown/parser.dart';
export 'src/markdown/search.dart';
export 'src/media/attachments.dart';
export 'src/media/bookmark.dart';
export 'src/media/media_index.dart';
export 'src/media/media_type.dart';
export 'src/models/note.dart';
export 'src/models/mindmap.dart';
export 'src/storage/workspace_types.dart';
export 'src/storage/workspace.dart'
    if (dart.library.js_interop) 'src/storage/workspace_memory.dart';
export 'src/update/version.dart';
export 'src/database/schema.dart';
export 'src/sync/backup_types.dart';
export 'src/sync/backup.dart'
    if (dart.library.js_interop) 'src/sync/backup_web.dart';
