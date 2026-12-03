import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_aplikasi/models/package_model.dart';
import 'package:flutter_aplikasi/models/user_model.dart';
import 'package:flutter_aplikasi/services/auth_service.dart';
import 'package:flutter_aplikasi/services/geo_calculation_service.dart';
import 'package:flutter_aplikasi/services/customer_repository.dart';
import 'package:flutter_aplikasi/utils/constants.dart';

void main() {
  group('Authentication & Role Access Tests', () {
    test('AuthService correctly authenticates Admin and Technician accounts', () async {
      final auth = AuthService();

      // 1. Login Admin sukses
      final adminUser = await auth.login('admin', 'admin123');
      expect(adminUser, isNotNull);
      expect(adminUser?.role, UserRole.admin);
      expect(adminUser?.isAdmin, isTrue);

      // 2. Logout
      auth.logout();
      expect(auth.currentUser, isNull);

      // 3. Login Teknisi sukses
      final techUser = await auth.login('tek_alpha', 'tek123');
      expect(techUser, isNotNull);
      expect(techUser?.role, UserRole.technician);
      expect(techUser?.isTechnician, isTrue);
      expect(techUser?.teamName, 'Tim Alpha (Budi & Doni)');

      // 4. Login dengan password salah harus gagal
      final failedUser = await auth.login('admin', 'salah_password');
      expect(failedUser, isNull);

      // 5. Login akun Admin pada tab Teknisi (dan sebaliknya) harus ditolak
      final wrongRoleAdmin = await auth.login(
        'admin',
        'admin123',
        expectedRole: UserRole.technician,
      );
      expect(wrongRoleAdmin, isNull);

      final wrongRoleTech = await auth.login(
        'tek_alpha',
        'tek123',
        expectedRole: UserRole.admin,
      );
      expect(wrongRoleTech, isNull);
    });
  });

  group('Smart Quality & Workflow Logic Tests', () {
    test('GeoCalculationService accurately finds nearest ODP and flags optimal coverage', () {
      final result = GeoCalculationService.findNearestOdp(-6.200100, 106.816700);

      expect(result['odp'], isNotNull);
      expect(result['distanceMeters'], lessThan(100.0));
      expect(result['isOptimal'], isTrue);
      expect(result['isCovered'], isTrue);
    });

    test('PackageModel parses speed label into Mbps correctly', () {
      final gigabit = PackageModel.fromJson({
        'id': 'p1',
        'name': 'Ultra',
        'speed': '1000',
        'price': 500000,
      });
      expect(gigabit.speed, '1 Gbps');
      expect(gigabit.speedMbps, 1000);

      final basic = PackageModel.fromJson({
        'id': 'p2',
        'name': 'Basic',
        'speedLabel': '50 Mbps',
        'harga': '150000',
      });
      expect(basic.speedMbps, 50);
      expect(basic.price, 150000);
      expect(basic.isActive, isTrue);

      expect(PackageModel.formatSpeedLabel(2500), '2.5 Gbps');
      expect(PackageModel.formatSpeedLabel(100), '100 Mbps');
    });

    test('CustomerRepository exposes empty, unmodifiable lists before fetching', () {
      final repo = CustomerRepository();
      expect(repo.customers, isEmpty);
      expect(repo.packages, isEmpty);
      expect(() => repo.customers.clear(), throwsUnsupportedError);
      expect(repo.findByCodeOrPhone('TIDAK-ADA'), isNull);
      expect(repo.getCustomersByStatus(CustomerStatus.menungguJadwal), isEmpty);
    });
  });
}
