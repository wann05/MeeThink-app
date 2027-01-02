import pathlib
p = pathlib.Path('lib/screens/main_screen.dart')
s = p.read_text(encoding='utf-8')
old = """import 'package:flutter_svg/flutter_svg.dart';"""
new = """import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';"""
if "lucide_icons_flutter/lucide_icons.dart" not in s:
    s = s.replace(old, new, 1)

s = s.replace("""  static const List<IconData> _icons = [
    Icons.home_outlined,
    Icons.meeting_room_outlined,
    Icons.restaurant_menu_outlined,
    Icons.confirmation_number_outlined,
    Icons.person_outline,
  ];""",
"""  static const List<IconData> _icons = [
    LucideIcons.house,
    LucideIcons.doorOpen,
    LucideIcons.utensils,
    LucideIcons.ticket,
    LucideIcons.userRound,
  ];""")

# also replace the special ticket svg usage? The instruction says "Navbar hanya ganti ikon" and gives lucide names: house, door-open, utensils, ticket, user-round
# current code uses SvgPicture for ticket (index 3). Need to replace with Icon to be consistent/lucide.
old2 = """            (i) => BottomNavigationBarItem(
              icon: i == 3
                  ? SvgPicture.asset(
                      'assets/icons/lucide-extended--ticket-percent-filled.svg',
                      width: 22,
                      height: 22,
                      colorFilter: ColorFilter.mode(
                        _index == i ? AppColors.brightPurple : AppColors.text,
                        BlendMode.srcATop,
                      ),
                    )
                  : Icon(_icons[i], size: 22),
              label: _labels[i],
            ),"""
new2 = """            (i) => BottomNavigationBarItem(
              icon: Icon(_icons[i], size: 22),
              label: _labels[i],
            ),"""
if old2 in s:
    s = s.replace(old2, new2)
    # remove flutter_svg import if no longer used
    if 'SvgPicture' not in s:
        s = s.replace("import 'package:flutter_svg/flutter_svg.dart';\n", '')
else:
    print('NOT FOUND')
p.write_text(s, encoding='utf-8')
print('ok')
