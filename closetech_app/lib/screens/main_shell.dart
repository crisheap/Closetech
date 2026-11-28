import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';
import 'add_flows.dart';
import 'closet_screen.dart';
import 'explore_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _pages = <Widget>[HomeScreen(), ClosetScreen(), ExploreScreen(), ProfileScreen()];

  void _openAddPanel() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        decoration: BoxDecoration(color: const Color(0xFF1C1C1C), borderRadius: BorderRadius.circular(28)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _panelOption(ctx, Icons.checkroom, 'Agregar al clóset', 'Combina tus prendas para cualquier ocasión', () {
            Navigator.pop(ctx);
            showAddMethodSheet(context, AddMode.closet);
          }),
          const Divider(color: Colors.white12, height: 1),
          _panelOption(ctx, Icons.person_outline, 'Agregar look', 'Crea tu historial de estilo visual', () {
            Navigator.pop(ctx);
            showAddMethodSheet(context, AddMode.look);
          }),
        ]),
      ),
    );
  }

  Widget _panelOption(BuildContext ctx, IconData icon, String title, String sub, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Container(
            width: 70,
            height: 70,
            decoration: const BoxDecoration(color: Color(0xFF2E2E2E), shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 15)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _navIcon(int i, IconData icon, String label) {
    final sel = _index == i;
    return Expanded(
      child: Semantics(
        button: true,
        selected: sel,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _index = i),
          child: Container(
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
                color: sel ? Colors.black.withOpacity(0.08) : Colors.transparent, borderRadius: BorderRadius.circular(26)),
            child: Icon(icon, size: 28, color: AppTheme.ink),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      body: Stack(children: [
        IndexedStack(index: _index, children: _pages),
        Positioned(
          left: 16,
          right: 96,
          bottom: 20,
          child: SafeArea(
            top: false,
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(34),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 18, offset: const Offset(0, 4))],
              ),
              child: Row(children: [
                _navIcon(0, Icons.home_outlined, 'Inicio'),
                _navIcon(1, Icons.checkroom_outlined, 'Clóset'),
                _navIcon(2, Icons.search, 'Explorar'),
                Expanded(
                  child: Semantics(
                   button: true,
                   selected: _index == 3,
                   label: 'Perfil',
                   excludeSemantics: true,
                   child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _index = 3),
                    child: Container(
                      height: 48,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                          color: _index == 3 ? Colors.black.withOpacity(0.08) : Colors.transparent,
                          borderRadius: BorderRadius.circular(26)),
                      child: Center(
                        child: ClipOval(
                          child: SizedBox(
                            width: 30,
                            height: 30,
                            child: FileImg(app.profile?.faceFile, placeholder: const Icon(Icons.person)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 20,
          child: SafeArea(
            top: false,
            child: Semantics(
             button: true,
             label: 'Agregar',
             excludeSemantics: true,
             child: GestureDetector(
              onTap: _openAddPanel,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.ink,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 14, offset: const Offset(0, 4))],
                ),
                child: const Icon(Icons.add, color: Colors.white, size: 34),
              ),
             ),
            ),
          ),
        ),
      ]),
    );
  }
}
