library;

import 'package:open_filex/open_filex.dart';

Future<bool> openLocalFile(String path) async {
  final result = await OpenFilex.open(path);
  return result.type == ResultType.done;
}
