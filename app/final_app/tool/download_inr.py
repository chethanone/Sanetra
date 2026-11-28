import urllib.request, urllib.parse, json, os

inr_files = [
    ('inr_500_note.jpg', 'India 500 INR, 2016, reverse.jpg'),
    ('inr_100_note.jpg', '100 Rupees 2018 Obverse.jpg'),
]

headers = {'User-Agent': 'SanetraVisionTester/1.0 (test@visionmission.org)'}

for local_name, wiki_file in inr_files:
    dest = os.path.join('test_images/online', local_name)
    if os.path.exists(dest):
        continue
    api_url = f"https://commons.wikimedia.org/w/api.php?action=query&titles=File:{urllib.parse.quote(wiki_file)}&prop=imageinfo&iiprop=url&format=json"
    req = urllib.request.Request(api_url, headers=headers)
    try:
        with urllib.request.urlopen(req) as resp:
            data = json.loads(resp.read().decode('utf-8'))
            for p in data['query']['pages'].values():
                if 'imageinfo' in p:
                    url = p['imageinfo'][0]['url']
                    print(f"Downloading {wiki_file}...")
                    dl_req = urllib.request.Request(url, headers=headers)
                    with urllib.request.urlopen(dl_req) as dl_resp, open(dest, 'wb') as f_out:
                        f_out.write(dl_resp.read())
                    print(f"Saved to {dest}")
                    break
    except Exception as e:
        print(f"Error {wiki_file}: {e}")
