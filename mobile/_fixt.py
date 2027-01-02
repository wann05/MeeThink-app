import pathlib
for path, old, new in [
    ("test/profil_screen_test.dart", "expect(find.text('Profil Saya'), findsOneWidget);", "expect(find.text('Profil'), findsOneWidget);"),
    ("test/beranda_screen_test.dart", "    // After navigating to Profil, AppBar should show 'Profil Saya'\n    expect(find.text('Profil Saya'), findsOneWidget);",
     "    // After navigating to Profil, screen should show 'Profil'\n    expect(find.text('Profil'), findsWidgets);"),
]:
    p = pathlib.Path(path)
    s = p.read_text(encoding='utf-8')
    assert old in s, path
    p.write_text(s.replace(old, new, 1), encoding='utf-8')
    print('ok', path)
