import sys, pathlib
sys.path.insert(0, str(pathlib.Path('build/pdf-tools').resolve()))
import fitz
d = fitz.open('build/The_Oxford_3000.pdf')
print('Pages:', len(d))
print(d[0].get_text()[:5000])
d[0].get_pixmap().save('build/oxford-page.png')
pathlib.Path('build/oxford-text.txt').write_text('\n'.join(p.get_text() for p in d), encoding='utf-8')
