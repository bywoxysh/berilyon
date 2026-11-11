import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/media/encoded_image_size.dart';
import 'package:berilyon_flutter/core/network/api_problem.dart';
import 'package:berilyon_flutter/data/services/profile_image_service.dart';

void main() {
  for (final extension in ['png', 'jpg', 'webp']) {
    test(
      'reads real synthetic $extension metadata without pixel decoding',
      () async {
        final bytes = await File(
          'test/fixtures/sample.$extension',
        ).readAsBytes();
        final size = encodedImageSize(bytes)!;
        expect((size.width, size.height), (9, 5));
        expect(size.allowed, isTrue);
      },
    );
  }
  test(
    'large compressed PNG dimensions are rejected before codec allocation',
    () async {
      final bytes = await File('test/fixtures/sample.png').readAsBytes();
      final header = ByteData.sublistView(bytes);
      header.setUint32(16, 100000);
      header.setUint32(20, 100000);
      expect(encodedImageSize(bytes)!.allowed, isFalse);
      await expectLater(
        const ProfileImageService().normalize(bytes),
        throwsA(
          isA<ApiProblem>().having(
            (e) => e.code,
            'code',
            'invalid_profile_image',
          ),
        ),
      );
    },
  );
  test('truncated and arbitrary headers fail safely', () {
    final random = Random(811);
    for (var i = 0; i < 1000; i++) {
      final bytes = Uint8List.fromList(
        List.generate(random.nextInt(100), (_) => random.nextInt(256)),
      );
      expect(() => encodedImageSize(bytes), returnsNormally);
    }
    expect(encodedImageSize(Uint8List(0)), isNull);
  });
}
