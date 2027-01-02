import pathlib
p = pathlib.Path('lib/screens/profil/profil_screen.dart')
s = p.read_text(encoding='utf-8')
old = """import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';"""
new = """import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';"""
assert old in s
p.write_text(s.replace(old, new, 1), encoding='utf-8')
print('ok')
