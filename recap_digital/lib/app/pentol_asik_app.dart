import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../local/local_store.dart';
import '../providers/auth_provider.dart';
import '../providers/management_provider.dart';
import '../providers/records_provider.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../screens/vendor_dashboard_screen.dart';
import '../services/api_service.dart';

class PentolAsikApp extends StatelessWidget {
  const PentolAsikApp({
    super.key,
    this.authProvider,
    this.apiService,
    this.localStore,
    this.enableConnectivityListener = true,
  });

  final AuthProvider? authProvider;
  final ApiService? apiService;
  final LocalStore? localStore;
  final bool enableConnectivityListener;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) =>
              (authProvider ?? AuthProvider(apiService: apiService))..init(),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ManagementProvider>(
          create: (ctx) => ManagementProvider(
            auth: ctx.read<AuthProvider>(),
            apiService: apiService,
          ),
          update: (ctx, auth, prev) =>
              prev ?? ManagementProvider(auth: auth, apiService: apiService),
        ),
        ChangeNotifierProxyProvider<AuthProvider, RecordsProvider>(
          create: (ctx) => RecordsProvider(
            auth: ctx.read<AuthProvider>(),
            apiService: apiService,
            localStore: localStore,
            enableConnectivityListener: enableConnectivityListener,
          ),
          update: (ctx, auth, prev) =>
              prev ??
              RecordsProvider(
                auth: auth,
                apiService: apiService,
                localStore: localStore,
                enableConnectivityListener: enableConnectivityListener,
              ),
        ),
      ],
      child: MaterialApp(
        title: 'Pentol Asik Digital',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: Consumer<AuthProvider>(
          builder: (context, auth, _) {
            if (!auth.initialized) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (!auth.isLoggedIn) {
              return const LoginScreen();
            }
            if (auth.isAdmin) {
              return const AdminDashboardScreen();
            }
            return const VendorDashboardScreen();
          },
        ),
      ),
    );
  }
}
