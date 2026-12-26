from pathlib import Path
import re

manifest = Path("android/app/src/main/AndroidManifest.xml")
if not manifest.exists():
    raise SystemExit("AndroidManifest.xml was not generated")

text = manifest.read_text(encoding="utf-8")
permissions = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_NETWORK_STATE",
]
for permission in permissions:
    tag = f'<uses-permission android:name="{permission}" />'
    if permission not in text:
        text = re.sub(r'(<manifest\\b[^>]*>)', r'\\1\\n    ' + tag, text, count=1)

manifest.write_text(text, encoding="utf-8")
print("Verified Android network permissions in AndroidManifest.xml")
