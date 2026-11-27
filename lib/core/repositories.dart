import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/common/modules_repository.dart';
import '../features/dashboard/dashboard_repository.dart';
import '../features/followup/followup_repository.dart';
import '../features/hr/hr_repository.dart';
import '../features/leads/lead_api.dart';
import '../features/leads/leads_repository.dart';
import '../features/projects/catalog_repository.dart';
import '../features/quotation/quotation_repository.dart';
import 'providers.dart';

final leadsRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return LeadsRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final followupRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return FollowupRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final catalogRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return CatalogRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final customerRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return CustomerRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final associateRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return AssociateRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final bookingRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return BookingRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final leadApiProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return LeadApi(ref.watch(apiProvider), s.userId, s.companyId);
});

final hrRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return HrRepository(ref.watch(apiProvider), s.userId, s.companyId);
});

final dashboardRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return DashboardRepository(ref.watch(apiProvider), s);
});

final quotationRepositoryProvider = Provider((ref) {
  final s = ref.watch(sessionProvider)!;
  return QuotationRepository(ref.watch(apiProvider), s.userId, s.companyId);
});
