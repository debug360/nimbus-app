import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hosting.dart';
import '../ui.dart';
import 'console.dart';
import 'deploy.dart';
import 'profile.dart';
import 'projects.dart';
import 'usage.dart';

/// Coquille principale Nimbus : 5 onglets conservés en mémoire.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  void _go(int i) {
    if (_index == i) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: [
            ConsoleScreen(
              onDeploy: () => _go(2),
              onProjects: () => _go(1),
              onUsage: () => _go(3),
            ),
            ProjectsScreen(onDeploy: () => _go(2)),
            DeployScreen(onDeployed: () => _go(1)),
            const UsageScreen(),
            ProfileScreen(onUsage: () => _go(3)),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: hairline(context))),
        ),
        child: ListenableBuilder(
          listenable: Hosting.instance,
          builder: (context, _) {
            final building = Hosting.instance.building;
            return NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _go,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Console',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: building > 0,
                    label: Text('$building'),
                    child: const Icon(Icons.dns_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: building > 0,
                    label: Text('$building'),
                    child: const Icon(Icons.dns_rounded),
                  ),
                  label: 'Projets',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.rocket_launch_outlined),
                  selectedIcon: Icon(Icons.rocket_launch_rounded),
                  label: 'Déployer',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.speed_outlined),
                  selectedIcon: Icon(Icons.speed_rounded),
                  label: 'Quotas',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profil',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
