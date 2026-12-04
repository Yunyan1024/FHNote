library;

import 'dart:io';

import 'package:video_player/video_player.dart';

VideoPlayerController? fileVideoController(String path) =>
    VideoPlayerController.file(File(path));
