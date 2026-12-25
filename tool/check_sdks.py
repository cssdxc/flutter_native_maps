"""Compare pinned versions with official stable release feeds. No automatic upgrades."""
import pathlib
import re
import subprocess
import sys
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]
MAVEN = ('https://dl.google.com/dl/android/maven2/com/google/android/gms/'
         'play-services-maps/maven-metadata.xml')
APPLE = 'https://developer.apple.com/news/releases/rss/releases.rss'


def feed(url):
    with urllib.request.urlopen(url, timeout=30) as response:
        return ET.parse(response)


def check(name, current, latest):
    print(f'{name}: selected {current}, latest stable {latest}')
    return current == latest


def main():
    gradle = (ROOT / 'android/build.gradle.kts').read_text()
    (maps,) = re.findall(r'com\.google\.android\.gms:play-services-maps:([\d.]+)"', gradle)
    stable = [v.text for v in feed(MAVEN).findall('versioning/versions/version')
              if re.fullmatch(r'\d+\.\d+\.\d+', v.text)]
    latest_maps = max(stable, key=lambda v: tuple(map(int, v.split('.'))))
    ok = check('Google Maps SDK', maps, latest_maps)
    if sys.platform == 'darwin':
        versions = [item.text for item in feed(APPLE).findall('channel/item/title')
                    if re.fullmatch(r'Xcode [\d.]+ \([A-Za-z0-9]+\)', item.text)]
        current = subprocess.check_output(['xcodebuild', '-version'], text=True).splitlines()
        selected = f"{current[0]} ({current[1].removeprefix('Build version ')})"
        ok = check('Apple toolchain', selected, versions[0]) and ok
    else:
        print('Xcode comparison requires macOS; run the macOS release check before tagging.')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
