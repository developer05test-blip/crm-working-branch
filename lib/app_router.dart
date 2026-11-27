import 'features/common/app_logs_screen.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/forgot_password_screen.dart';
import 'features/calls/call_analytics_screen.dart';
import 'features/auth/guest_home_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/followup/add_followup_screen.dart';
import 'features/associates/associate_form_screen.dart';
import 'features/associates/associates_screen.dart';
import 'features/bookings/booking_detail_screen.dart';
import 'features/birthday/birthday_screen.dart';
import 'features/bookings/booking_form_screen.dart';
import 'features/bookings/bookings_screen.dart';
import 'features/common/coming_soon_screen.dart';
import 'features/customers/customer_form_screen.dart';
import 'features/customers/customers_screen.dart';
import 'features/dashboard/global_search_screen.dart';
import 'features/dashboard/notifications_screen.dart';
import 'features/dashboard/profile_screen.dart';
import 'features/followup/followup_screen.dart';
import 'features/home_screen.dart';
import 'features/hr/attendance_screen.dart';
import 'features/hr/expense_screens.dart';
import 'features/leads/followup_history_screen.dart';
import 'features/leads/lead_detail_screen.dart';
import 'features/leads/lead_form_screen.dart';
import 'features/leads/lead_module_screen.dart';
import 'features/inventory/inventory_screen.dart';
import 'features/ivr/ivr_screen.dart';
import 'features/post/post_screen.dart';
import 'features/quotation/quotation_form_screen.dart';
import 'features/quotation/quotation_screen.dart';
import 'features/inventory/inventory_units_view.dart';
import 'features/projects/open_projects_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/settings/refer_screen.dart';
import 'features/settings/dashboard_style_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/team/team_tree_screen.dart';
import 'features/projects/project_detail_screen.dart';
import 'features/projects/projects_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (_, _) => const SplashScreen()),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    GoRoute(
      path: '/forgot-password',
      builder: (_, state) =>
          ForgotPasswordScreen(initialDomain: state.extra as String? ?? ''),
    ),
    GoRoute(path: '/app-logs', builder: (_, _) => const AppLogsScreen()),
    GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
    GoRoute(
      path: '/call-analytics',
      builder: (_, _) => const CallAnalyticsScreen(),
    ),
    GoRoute(path: '/guest', builder: (_, _) => const GuestHomeScreen()),
    GoRoute(
      path: '/leads',
      builder: (_, state) => LeadModuleScreen(
        visit: false,
        initialTab: (state.extra as Map?)?['tab'] as int? ?? 0,
      ),
    ),
    GoRoute(
      path: '/followups',
      builder: (_, state) {
        final m = Map<String, dynamic>.from((state.extra as Map?) ?? {});
        return FollowupScreen(
          standalone: true,
          initialTab: m['tab'] as int? ?? 0,
          initialKind: m['kind'] as int? ?? 0,
          statusId: m['status'] as String? ?? '',
        );
      },
    ),
    GoRoute(
      path: '/notifications',
      builder: (_, _) => const NotificationsScreen(),
    ),
    GoRoute(path: '/search', builder: (_, _) => const GlobalSearchScreen()),
    GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
    GoRoute(
      path: '/closed-leads',
      builder: (_, _) => const LeadModuleScreen(visit: false, initialTab: 6),
    ),
    GoRoute(
      path: '/visits',
      builder: (_, _) => const LeadModuleScreen(visit: true),
    ),
    GoRoute(
      path: '/lead-detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return LeadDetailScreen(
          id: m['id'] as String,
          visit: m['visit'] as bool,
          closed: m['closed'] == true,
        );
      },
    ),
    GoRoute(
      path: '/lead-form',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return LeadFormScreen(
          visit: m['visit'] as bool,
          id: m['id'] as String?,
          fromLead: m['fromLead'] as String?,
          prefillName: m['name'] as String?,
          prefillPhone: m['phone'] as String?,
          customerId: m['customerId'] as String?,
          prefillWhatsapp: m['whatsapp'] as String?,
        );
      },
    ),
    GoRoute(
      path: '/followup-history',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return FollowupHistoryScreen(
          refNo: m['refNo'] as String,
          type: m['type'] as int,
          name: m['name'] as String,
        );
      },
    ),
    GoRoute(path: '/projects', builder: (_, _) => const ProjectsScreen()),
    GoRoute(path: '/inventory', builder: (_, _) => const InventoryScreen()),
    GoRoute(
      path: '/inventory/units',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return InventoryUnitsScreen(
          projectId: m['projectId'] as String,
          name: m['name'] as String,
          projectType: (m['type'] as String?) ?? '',
        );
      },
    ),
    GoRoute(
      path: '/project-detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return ProjectDetailScreen(
          project: Map<String, dynamic>.from(m['project'] as Map),
        );
      },
    ),
    GoRoute(
      path: '/open-projects',
      builder: (_, _) => const OpenProjectsScreen(),
    ),
    GoRoute(
      path: '/open-project-detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return OpenProjectDetailScreen(
          plotId: m['plotId'] as String,
          item: Map<String, dynamic>.from(m['item'] as Map),
        );
      },
    ),
    GoRoute(path: '/customers', builder: (_, _) => const CustomersScreen()),
    GoRoute(
      path: '/customers/form',
      builder: (_, state) {
        final m = state.extra as Map?;
        return CustomerFormScreen(id: m?['id'] as String?);
      },
    ),
    GoRoute(
      path: '/customers/detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return CustomerDetailScreen(
          id: m['id'] as String,
          name: m['name'] as String,
        );
      },
    ),
    GoRoute(path: '/associates', builder: (_, _) => const AssociatesScreen()),
    GoRoute(
      path: '/associates/form',
      builder: (_, state) {
        final m = state.extra as Map?;
        return AssociateFormScreen(associateId: m?['id'] as String?);
      },
    ),
    GoRoute(
      path: '/associates/detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return AssociateDetailScreen(
          id: m['id'] as String,
          name: m['name'] as String,
        );
      },
    ),
    GoRoute(path: '/bookings', builder: (_, _) => const BookingsScreen()),
    GoRoute(
      path: '/bookings/form',
      builder: (_, state) {
        final m = state.extra is Map
            ? Map<String, dynamic>.from(state.extra! as Map)
            : const {};
        return BookingFormScreen(
          visitId: m['visitId'] as String?,
          bookingId: m['bookingId'] as String?,
        );
      },
    ),
    GoRoute(
      path: '/bookings/detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return BookingDetailScreen(
          id: m['id'] as String,
          name: m['name'] as String,
        );
      },
    ),
    GoRoute(path: '/attendance', builder: (_, _) => const AttendanceScreen()),
    GoRoute(path: '/expense', builder: (_, _) => const ExpenseScreen()),
    GoRoute(
      path: '/expense/detail',
      builder: (_, state) {
        final m = Map<String, dynamic>.from(state.extra! as Map);
        return ExpenseDetailScreen(
          id: m['id'] as String,
          canPrint: m['canPrint'] == true,
        );
      },
    ),
    GoRoute(
      path: '/expense/form',
      builder: (_, state) {
        final m = state.extra as Map?;
        return ExpenseFormScreen(id: m?['id'] as String?);
      },
    ),
    GoRoute(path: '/birthday', builder: (_, _) => const BirthdayScreen()),
    GoRoute(path: '/ivr', builder: (_, _) => const IvrScreen()),
    GoRoute(path: '/quotation', builder: (_, _) => const QuotationScreen()),
    GoRoute(
      path: '/quotation/form',
      builder: (_, state) {
        final m = state.extra as Map?;
        return QuotationFormScreen(
          item: m?['item'] == null
              ? null
              : Map<String, dynamic>.from(m!['item'] as Map),
        );
      },
    ),
    GoRoute(path: '/posts', builder: (_, _) => const PostScreen()),
    GoRoute(path: '/team-tree', builder: (_, _) => const TeamTreeScreen()),
    GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen()),
    GoRoute(
      path: '/report',
      builder: (_, state) => ReportScreen(title: state.extra as String),
    ),
    GoRoute(path: '/refer', builder: (_, _) => const ReferScreen()),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(
      path: '/settings/dashboard',
      builder: (_, _) => const DashboardStyleScreen(),
    ),
    GoRoute(
      path: '/change-password',
      builder: (_, _) => const ChangePasswordScreen(),
    ),
    GoRoute(
      path: '/coming-soon',
      builder: (_, state) =>
          ComingSoonScreen(title: state.extra as String? ?? ''),
    ),
    GoRoute(
      path: '/add-followup',
      builder: (_, state) => AddFollowupScreen(
        args: AddFollowupArgs.fromMap(
          Map<String, dynamic>.from(state.extra! as Map),
        ),
      ),
    ),
  ],
);
