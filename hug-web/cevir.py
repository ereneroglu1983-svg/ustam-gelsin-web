# cevir.py - jobs.ts -> kategoriler.json
import re, json

t = open('hug-web/veri/jobs.ts', encoding='utf-8').read()
j = [{'ad': a, 'slug': s} for a, s in re.findall(r'name: "([^"]+)", slug: "([^"]+)"', t)]
open('hug-web/veri/kategoriler.json', 'w', encoding='utf-8').write(
    json.dumps(j, ensure_ascii=False, indent=2))
print(len(j), 'kategori yazildi')
