import re
import pathlib

p = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = p.read_text(encoding='utf-8')

# Accès internet en version release
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)

# Autorise l'ouverture des liens https dans le navigateur (Android 11+)
view = '<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>'
if '<queries>' in s:
    s = s.replace('<queries>', '<queries>\n        ' + view, 1)
else:
    s = s.replace('<application', '<queries>' + view + '</queries>\n    <application', 1)

# Nom affiché sous l'icône
s = re.sub(r'android:label="[^"]*"', 'android:label="Mes cadeaux"', s, count=1)

p.write_text(s, encoding='utf-8')
print('Manifest patché')
