import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/feature/noticeboard/data/datasource/noticeboard_remote_datasource.dart';
import 'package:registro_elettronico/feature/noticeboard/domain/model/attachment_domain_model.dart';
import 'package:registro_elettronico/feature/noticeboard/domain/model/notice_domain_model.dart';

void main() {
  test('attachment download path uses the real attach number, not 101', () {
    final notice = NoticeDomainModel(id: 40000001, code: 'CF');
    final attachment = AttachmentDomainModel(
      id: null,
      pubId: 40000001,
      fileName: 'Circolare.pdf',
      attachNumber: 1,
    );

    final path = noticeAttachmentPath(notice, attachment);

    expect(path, '/students/{studentId}/noticeboard/attach/CF/40000001/1');
    expect(path.contains('/101'), isFalse);
  });
}
