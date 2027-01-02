import pathlib
p = pathlib.Path('lib/screens/profil/profil_screen.dart')
s = p.read_text(encoding='utf-8')
idx = s.find('class _UbahPasswordDialog')
assert idx > 0
bottom = s[idx:]
bottom = bottom.replace('_cardShape()', '_dialogShape()')
top = open('_top.dart','r',encoding='utf-8').read()
p.write_text(top + bottom, encoding='utf-8')
print('ok', len(top+bottom))
