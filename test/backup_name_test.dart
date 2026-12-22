import 'package:flutter_test/flutter_test.dart';

import 'package:ah_developer_kiryana_store/backup/backup_helper.dart';

void main() {
  test('backup file naam mein dukaan ka naam (file ke liye mehfooz)', () {
    expect(BackupHelper.fileSafe('Ali Garments & Co.'), 'Ali_Garments_Co');
    expect(BackupHelper.fileSafe('  نیو شوز  '), 'نیو_شوز');
    expect(BackupHelper.fileSafe('***'), 'HannaGarments');
    expect(BackupHelper.fileSafe('A' * 60).length, 40);
  });
}
