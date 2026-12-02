import 'package:flutter/material.dart';
import '../theme/miteru_theme.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import 'my_list_screen.dart';
import 'profile_screen.dart';
import '../widgets/miteru_ui.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;
  
  // Misma clave en ambos diseños: al cruzar el ancho de escritorio las pestañas se mueven, no se recrean.
  final _stackKey = GlobalKey();

  final _listFilter = ValueNotifier('all');

  late final List<Widget> _screens = [
    const HomeScreen(),
    const SearchScreen(),
    MyListScreen(filter: _listFilter),
    ProfileScreen(onOpenList: (status) {
      _listFilter.value = status;
      setState(() => _currentIndex = 2);
    }),
  ];

  @override
  void dispose() {
    _listFilter.dispose();
    super.dispose();
  }

  Widget _buildLogo() {
    // Wordmark del sistema de diseño: nombre en display + punto bermellón.
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('Miteru', style: miteruDisplay(fontSize: 24)),
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(left: 2, bottom: 6),
          decoration: const BoxDecoration(color: MiteruColors.brand, shape: BoxShape.circle),
        ),
      ],
    );
  }

  /// Pestaña de la barra superior (escritorio ancho).
  Widget _topTab(int index, IconData icon, IconData selectedIcon, String label) {
    final selected = _currentIndex == index;
    return Semantics(
      selected: selected,
      child: TextButton.icon(
        onPressed: () => setState(() => _currentIndex = index),
        icon: Icon(selected ? selectedIcon : icon, size: 20),
        label: Text(label),
        style: TextButton.styleFrom(
          foregroundColor: selected ? MiteruColors.brandText : MiteruColors.inkMuted,
          backgroundColor: selected ? MiteruColors.brandSoft : null,
          textStyle: TextStyle(fontSize: 14, fontWeight: selected ? FontWeight.w700 : FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // Escritorio ancho: barra superior. Tablet: barra lateral. Móvil: barra inferior.
    final isWide = width >= kBpDesktop;
    final isDesktop = width >= 600;

    return Scaffold(
      backgroundColor: MiteruColors.bg000, // Fondo base
      
      appBar: isWide
          ? AppBar(
              backgroundColor: MiteruColors.bg100,
              elevation: 0,
              scrolledUnderElevation: 0,
              toolbarHeight: 64,
              shape: const Border(bottom: BorderSide(color: MiteruColors.line)),
              titleSpacing: 0,
              title: ContentWidth(
                child: Row(
                  children: [
                    _buildLogo(),
                    const SizedBox(width: 32),
                    _topTab(0, Icons.home_outlined, Icons.home_rounded, 'Inicio'),
                    const SizedBox(width: 4),
                    _topTab(1, Icons.search_rounded, Icons.search_rounded, 'Buscar'),
                    const SizedBox(width: 4),
                    _topTab(2, Icons.bookmark_border_rounded, Icons.bookmark_rounded, 'Mi Lista'),
                    const SizedBox(width: 4),
                    _topTab(3, Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
                  ],
                ),
              ),
            )
          : AppBar(
              title: _buildLogo(),
              centerTitle: true, // Siempre centrado (tablet y celular)
              backgroundColor: MiteruColors.bg000,
              elevation: 0,
              scrolledUnderElevation: 0,
            ),

      body: isDesktop && !isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _currentIndex,
                  onDestinationSelected: (index) {
                    setState(() => _currentIndex = index);
                  },
                  labelType: NavigationRailLabelType.all,
                  useIndicator: true,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: Text('Inicio'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.search_rounded),
                      selectedIcon: Icon(Icons.search_rounded),
                      label: Text('Buscar'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.bookmark_border_rounded),
                      selectedIcon: Icon(Icons.bookmark_rounded),
                      label: Text('Mi Lista'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: Text('Perfil'),
                    ),
                  ],
                ),
                const VerticalDivider(thickness: 1, width: 1, color: MiteruColors.line),
                
                Expanded(
                  child: IndexedStack(
                    key: _stackKey,
                    index: _currentIndex,
                    children: _screens,
                  ),
                ),
              ],
            )
          : IndexedStack(
              key: _stackKey,
              index: _currentIndex,
              children: _screens,
            ),
      
      // Colores de la barra: navigationBarTheme en theme/miteru_theme.dart.
      bottomNavigationBar: isDesktop ? null : NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Buscar',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: 'Mi Lista',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
