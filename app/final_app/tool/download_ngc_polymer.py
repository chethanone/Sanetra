import urllib.request, urllib.parse, json, os

os.makedirs('test_images/online', exist_ok=True)

ngc_and_polymer_files = [
    ('ngc_all_series.png', 'Philippine_peso_NGC_series_banknotes.png'),
    ('ngc_20_obv.jpg', 'PHP_20_obv.jpg'),
    ('ngc_50_obv.jpg', 'PHP_50_obv.jpg'),
    ('ngc_100_obv.jpg', 'PHP_100_obv_(new).jpg'),
    ('ngc_500_obv.jpg', 'PHP_500_obv.jpg'),
    ('ngc_1000_obv.jpg', 'PHP_1000_obv_(old).jpg'),
    ('polymer_50_obv.jpg', 'First_Philippine_Polymer_Banknote_-_50_piso_-_obverse.jpg'),
    ('polymer_100_obv.jpg', 'First_Philippine_Polymer_Banknote_-_100_piso_-_obverse.jpg'),
    ('polymer_500_obv.jpg', 'First_Philippine_Polymer_Banknote_-_500_piso_-_obverse.jpg'),
    ('polymer_1000_obv.jpg', 'First_Philippine_Polymer_Banknote_-_1000_piso_-_obverse.jpg'),
]

headers = {'User-Agent': 'SanetraVisionTester/1.0 (contact@visionmission.org)'}

for local_name, wiki_name in ngc_and_polymer_files:
    dest = os.path.join('test_images/online', local_name)
    if os.path.exists(dest):
        print(f"Already exists: {dest}")
        continue
    api_url = f"https://en.wikipedia.org/w/api.php?action=query&titles=File:{urllib.parse.quote(wiki_name)}&prop=imageinfo&iiprop=url&format=json"
    req = urllib.request.Request(api_url, headers=headers)
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode('utf-8'))
            for p in data['query']['pages'].values():
                if 'imageinfo' in p:
                    url = p['imageinfo'][0]['url']
                    print(f"Downloading {wiki_name} from {url}...")
                    dl_req = urllib.request.Request(url, headers=headers)
                    with urllib.request.urlopen(dl_req) as dl_resp, open(dest, 'wb') as f_out:
                        f_out.write(dl_resp.read())
                    print(f"Saved: {dest} ({os.path.getsize(dest)} bytes)")
                    break
    except Exception as e:
        print(f"Error {wiki_name}: {e}")
