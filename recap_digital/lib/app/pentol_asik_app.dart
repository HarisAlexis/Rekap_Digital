import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../local/local_store.dart';
import '../providers/auth_provider.dart';
import '../providers/management_provider.dart';
import '../providers/records_provider.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/vendor_dashboard_screen.dart';

class PentolAsikApp extends StatelessWidget {
  const PentolAsikApp({super.key, this.authProvider, this.localStore});

  final AuthProvider? authProvider;
  final LocalStore? localStore;

  @override
  Widget build(BuildContext context) {
    final store = localStore ?? createPlatformLocalStore();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => (authProvider ?? AuthProvider())..init(),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ManagementProvider>(
          create: (ctx) => ManagementProvider(
            auth: ctx.read<AuthProvider>(),
            localStore: store,
          ),
          update: (ctx, auth, prev) =>
              prev ?? ManagementProvider(auth: auth, localStore: store),
        ),
        ChangeNotifierProxyProvider<AuthProvider, RecordsProvider>(
          create: (ctx) => RecordsProvider(
            auth: ctx.read<AuthProvider>(),
            localStore: store,
          ),
          update: (ctx, auth, prev) =>
              prev ?? RecordsProvider(auth: auth, localStore: store),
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
            if (auth.isVendor) {
              return const VendorDashboardScreen();
            }
            return const AdminDashboardScreen();
          },
        ),
      ),
    );
  }
}
