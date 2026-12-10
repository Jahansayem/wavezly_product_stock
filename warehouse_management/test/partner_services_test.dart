import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wavezly/models/partner_service.dart';
import 'package:wavezly/services/partner_services_service.dart';

void main() {
  group('PartnerService.fromJson', () {
    test('reads every column', () {
      final s = PartnerService.fromJson({
        'id': 'a1',
        'title': ' রিচার্জ ',
        'description': 'বিল পেমেন্ট',
        'icon': 'bolt',
        'url': 'https://example.com',
        'sort_order': 30,
      });
      expect(s.id, 'a1');
      expect(s.title, 'রিচার্জ');
      expect(s.icon, 'bolt');
      expect(s.url, 'https://example.com');
      expect(s.sortOrder, 30);
      expect(s.isComingSoon, isFalse);
    });

    test('null or blank url is coming soon, blank icon falls back', () {
      expect(
        PartnerService.fromJson({'id': 'x', 'title': 't', 'url': null})
            .isComingSoon,
        isTrue,
      );
      final blank =
          PartnerService.fromJson({'id': 'x', 'title': 't', 'url': '  ', 'icon': ''});
      expect(blank.isComingSoon, isTrue);
      expect(blank.url, isNull);
      expect(blank.icon, 'storefront');
    });

    test('round-trips through toJson', () {
      const s = PartnerService(id: 'b', title: 'T', url: 'https://x.y');
      final back = PartnerService.fromJson(s.toJson());
      expect(back.url, s.url);
      expect(back.title, s.title);
    });
  });

  group('PartnerServicesService', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('returns sorted rows and caches them', () async {
      final service = PartnerServicesService(
        fetcher: () async => [
          {'id': '2', 'title': 'B', 'sort_order': 20},
          {'id': '1', 'title': 'A', 'sort_order': 10},
          {'id': '3', 'title': '', 'sort_order': 5},
        ],
      );
      final rows = await service.fetch();
      expect(rows.map((s) => s.id), ['1', '2']);

      final cached = await service.loadCached();
      expect(cached!.map((s) => s.id), ['1', '2']);
    });

    test('falls back to cache when the fetch fails', () async {
      SharedPreferences.setMockInitialValues({
        PartnerServicesService.cacheKey: jsonEncode([
          {'id': 'c', 'title': 'Cached', 'sort_order': 1},
        ]),
      });
      final service =
          PartnerServicesService(fetcher: () async => throw Exception('offline'));
      final rows = await service.fetch();
      expect(rows.single.title, 'Cached');
    });

    test('falls back to the four defaults with no cache', () async {
      final service =
          PartnerServicesService(fetcher: () async => throw Exception('offline'));
      final rows = await service.fetch();
      expect(rows, hasLength(4));
      expect(rows.every((s) => s.isComingSoon), isTrue);
    });
  });
}
