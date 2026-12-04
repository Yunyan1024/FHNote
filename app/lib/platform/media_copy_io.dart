library;

import 'dart:io';

import 'package:notecode_core/notecode_core.dart' as nc;

Future<String?> copyIntoWorkspace(
  nc.Workspace ws,
  String srcPath, {
  String? name,
}) => ws.copyAttachment(File(srcPath), name: name);
