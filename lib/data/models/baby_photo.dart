import 'attachment.dart';

/// 成长相册用：一张照片，加上它所属记录的时间与类别。
class BabyPhoto {
  const BabyPhoto({
    required this.attachment,
    required this.entryTs,
    required this.category,
  });

  final Attachment attachment;
  final int entryTs;
  final String category;

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(entryTs);
}
