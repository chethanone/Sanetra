import urllib.request
import urllib.parse
import json
import os

os.makedirs('test_images/online', exist_ok=True)

files_to_download = [
    # Multiple notes & coins mixed together
    ('php_mixed_notes_coins.jpg', '08 Philippine peso PHP currency - banknotes and coins of Philippine money.jpg'),
    # 500 Peso note
    ('php_500_note.jpg', 'NDS_obverse_500_Philippine_peso_bill.jpg'),
    # 100 Peso note
    ('php_100_note.jpg', 'NDS_obverse_100_Philippine_peso_bill.jpg'),
    # 20 Peso note
    ('php_20_note.jpg', 'NDS_reverse_20_Philippine_peso_bill.jpg'),
    # 50 Peso note
    ('php_50_note.jpg', 'NDS_obverse_50_Philippine_peso_bill.jpg'),
    # 1000 Peso note
    ('php_1000_note.jpg', 'NDS_obverse_1000_Philippine_peso_bill.jpg'),
]

headers = {'User-Agent': 'SanetraVisionTester/1.0 (test@visionmission.org)'}

for local_name, wiki_file in files_to_download:
    dest = os.path.join('test_images/online', local_name)
    if os.path.exists(dest):
        print(f"Already exists: {dest}")
        continue
    api_url = f"https://commons.wikimedia.org/w/api.php?action=query&titles=File:{urllib.parse.quote(wiki_file)}&prop=imageinfo&iiprop=url&format=json"
    req = urllib.request.Request(api_url, headers=headers)
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode('utf-8'))
            pages = data['query']['pages']
            url = None
            for p in pages.values():
                if 'imageinfo' in p:
                    url = p['imageinfo'][0]['url']
                    break
            if url:
                print(f"Downloading {wiki_file} from {url}...")
                dl_req = urllib.request.Request(url, headers=headers)
                with urllib.request.urlopen(dl_req) as dl_resp, open(dest, 'wb') as f_out:
                    f_out.write(dl_resp.read())
                print(f"Saved to {dest} ({os.path.getsize(dest)} bytes)")
    except Exception as e:
        print(f"Error downloading {wiki_file}: {e}")

# Also download polymer 1000 banknote image from direct public source
polymer_url = "https://currencyaffairs.org/wp-content/uploads/2023/04/1000-peso-vs-2.jpg"
poly_dest = os.path.join('test_images/online', 'php_1000_polymer.jpg')
if not os.path.exists(poly_dest):
    try:
        print(f"Downloading 1000 polymer note from {polymer_url}...")
        p_req = urllib.request.Request(polymer_url, headers=headers)
        with urllib.request.urlopen(p_req) as p_resp, open(poly_dest, 'wb') as p_out:
            p_out.write(p_resp.read())
        print(f"Saved polymer note to {poly_dest} ({os.path.getsize(poly_dest)} bytes)")
    except Exception as e:
        print(f"Error downloading polymer note: {e}")
