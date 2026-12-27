import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';

class ZoomableImageDialog extends ConsumerStatefulWidget {
  const ZoomableImageDialog({
    super.key,
    required this.title,
    required this.apiPath,
  });

  final String title;
  final String apiPath;

  static Future<void> show(BuildContext context, {required String title, required String apiPath}) {
    return showDialog<void>(
      context: context,
      builder: (_) => ZoomableImageDialog(title: title, apiPath: apiPath),
    );
  }

  @override
  ConsumerState<ZoomableImageDialog> createState() => _ZoomableImageDialogState();
}

class _ZoomableImageDialogState extends ConsumerState<ZoomableImageDialog> {
  late Future<Uint8List> _imageFuture;

  @override
  void initState() {
    super.initState();
    _imageFuture = _loadBytes();
  }

  Future<Uint8List> _loadBytes() async {
    final dio = ref.read(dioProvider);
    final response = await guardApi(
      () => dio.get<List<int>>(
        widget.apiPath,
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    return Uint8List.fromList(response.data ?? const []);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: FutureBuilder<Uint8List>(
          future: _imageFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Could not load image: ${snapshot.error}'));
            }
            final bytes = snapshot.data;
            if (bytes == null || bytes.isEmpty) {
              return const Center(child: Text('No image available.'));
            }
            return Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5.0,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            );
          },
        ),
      ),
    );
  }
}
