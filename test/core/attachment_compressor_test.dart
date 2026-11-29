import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:yayangji/core/media/attachment_limits.dart';
import 'package:yayangji/core/media/photo_compressor.dart';

Uint8List _jpeg(int width, int height, {int r = 120, int g = 160, int b = 200}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

void main() {
  group('照片压缩', () {
    test('横图长边压到 1600，宽高比不变，缩略图长边 320', () {
      final result = compressPhotoBytes(_jpeg(3000, 2000));
      expect(result.errorCode, '');
      expect(result.ok, isTrue);
      expect(result.width, 1600);
      expect(result.height, 1067);
      final thumb = img.decodeJpg(result.thumbBytes!)!;
      expect(thumb.width, 320);
      expect(thumb.height, 213);
    });

    test('竖图同样按长边 1600 缩放', () {
      final result = compressPhotoBytes(_jpeg(2000, 3000));
      expect(result.width, 1067);
      expect(result.height, 1600);
    });

    test('小图不放大', () {
      final result = compressPhotoBytes(_jpeg(800, 600));
      expect(result.width, 800);
      expect(result.height, 600);
      expect(img.decodeJpg(result.thumbBytes!)!.width, 320);
    });

    test('体积压到上限以内', () {
      final result = compressPhotoBytes(_jpeg(1600, 1200));
      expect(result.ok, isTrue);
      expect(result.bytes!.length, lessThanOrEqualTo(PhotoLimits.maxBytes));
    });

    test('透明 PNG 转 JPEG 后铺白底，不留黑块', () {
      final image = img.Image(width: 400, height: 300, numChannels: 4);
      img.fill(image, color: img.ColorRgba8(0, 0, 0, 0));
      img.fillRect(
        image,
        x1: 100,
        y1: 60,
        x2: 299,
        y2: 239,
        color: img.ColorRgba8(220, 30, 30, 255),
      );
      final png = Uint8List.fromList(img.encodePng(image));
      final result = compressPhotoBytes(png);
      expect(result.ok, isTrue);
      final out = img.decodeJpg(result.bytes!)!;
      final corner = out.getPixel(2, 2);
      expect(corner.r, greaterThan(235));
      expect(corner.g, greaterThan(235));
      expect(corner.b, greaterThan(235));
      final center = out.getPixel(200, 150);
      expect(center.r, greaterThan(180));
      expect(center.g, lessThan(90));
    });

    test('EXIF 方向 6 的照片先摆正再缩放，不会躺倒', () {
      final image = img.Image(width: 400, height: 200);
      img.fill(image, color: img.ColorRgb8(40, 90, 200));
      image.exif.imageIfd.orientation = 6;
      final bytes = Uint8List.fromList(img.encodeJpg(image, quality: 90));

      final result = compressPhotoBytes(bytes);
      expect(result.ok, isTrue);
      expect(result.width, 200);
      expect(result.height, 400);
    });

    test('空文件、超大源文件、坏数据都给出可提示的错误码', () {
      expect(compressPhotoBytes(Uint8List(0)).errorCode, 'empty');
      expect(
        compressPhotoBytes(
          Uint8List.fromList(List.filled(100, 1)),
          maxSourceBytes: 10,
        ).errorCode,
        'too_large_source',
      );
      expect(
        compressPhotoBytes(Uint8List.fromList(List.filled(400, 9))).errorCode,
        'decode',
      );
    });

    test('压不进上限时返回 too_large', () {
      final result = compressPhotoBytes(
        _jpeg(1200, 900),
        maxBytes: 300,
        attempts: 2,
      );
      expect(result.errorCode, 'too_large');
      expect(result.ok, isFalse);
    });

    test('错误码都有中文提示', () {
      for (final code in [
        'empty',
        'decode',
        'too_large_source',
        'too_large',
        'video_too_large',
        'quota',
        'write',
        'meta',
        'not_found',
      ]) {
        expect(kAttachmentMessages[code], isNotEmpty);
      }
      expect(kAttachmentMessages['decode'], contains('HEIC'));
      expect(kAttachmentMessages['meta'], contains('回滚'));
    });
  });

  group('路径规则', () {
    test('附件路径挂在宝宝与记录目录下，非法字符被清掉', () {
      final path = buildAttachmentPath('baby 1', 'entry/2', 'a123', 'jpg');
      expect(path, 'attachments/baby1/entry2/a123.jpg');
    });

    test('缩略图由主路径确定性推导', () {
      expect(
        thumbPathOf('attachments/b1/e1/a1.jpg'),
        'attachments/b1/e1/a1_t.jpg',
      );
      expect(
        thumbPathOf('attachments/b1/e1/a1.png'),
        'attachments/b1/e1/a1_t.jpg',
      );
    });

    test('体积文案与旧版一致', () {
      expect(formatBytes(900), '900 B');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(1258291), '1.20 MB');
    });
  });
}
