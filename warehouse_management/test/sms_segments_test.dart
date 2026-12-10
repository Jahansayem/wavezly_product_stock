import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/screens/marketing/sms_recipient.dart';
import 'package:wavezly/services/sms_service.dart';

void main() {
  group('SmsService.countSegments', () {
    test('GSM text: 160 chars is one SMS, 161 is two', () {
      expect(SmsService.countSegments('a' * 160).segments, 1);
      final long = SmsService.countSegments('a' * 161);
      expect(long.unicode, isFalse);
      expect(long.segments, 2);
      expect(SmsService.countSegments('a' * 306).segments, 2);
      expect(SmsService.countSegments('a' * 307).segments, 3);
    });

    test('Bangla text: 70 per SMS, 67 per part when longer', () {
      expect(SmsService.countSegments('ক' * 70).segments, 1);
      final info = SmsService.countSegments('ক' * 71);
      expect(info.unicode, isTrue);
      expect(info.segments, 2);
      expect(SmsService.countSegments('ক' * 134).segments, 2);
      expect(SmsService.countSegments('ক' * 135).segments, 3);
    });

    test('one Bangla character makes the whole text Unicode', () {
      final info = SmsService.countSegments('${'a' * 69}ক');
      expect(info.unicode, isTrue);
      expect(info.units, 70);
      expect(info.segments, 1);
      expect(SmsService.countSegments('${'a' * 70}ক').segments, 2);
    });

    test('GSM extension characters count twice', () {
      final info = SmsService.countSegments('{}[]~');
      expect(info.unicode, isFalse);
      expect(info.units, 10);
      expect(SmsService.countSegments('${'a' * 159}~').segments, 2);
    });

    test('display limit follows the encoding and part count', () {
      expect(SmsService.countSegments('hello').displayLimit, 160);
      expect(SmsService.countSegments('হ্যালো').displayLimit, 70);
      expect(SmsService.countSegments('ক' * 71).displayLimit, 134);
    });
  });

  group('normalizeBdMobile', () {
    test('accepts local, +880 and Bangla-digit forms', () {
      expect(normalizeBdMobile('01711123456'), '01711123456');
      expect(normalizeBdMobile('+880 1711-123456'), '01711123456');
      expect(normalizeBdMobile('8801711123456'), '01711123456');
      expect(normalizeBdMobile('০১৭১১১২৩৪৫৬'), '01711123456');
    });

    test('rejects other numbers', () {
      expect(normalizeBdMobile('0171112345'), isNull);
      expect(normalizeBdMobile('01211123456'), isNull);
      expect(normalizeBdMobile('029876543'), isNull);
      expect(normalizeBdMobile(null), isNull);
    });
  });
}
