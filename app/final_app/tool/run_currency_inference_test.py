import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFile
ImageFile.LOAD_TRUNCATED_IMAGES = True
import onnxruntime as ort

PHP_BANKNOTE_CLASSES = [
    "PHP_PAPER_20",
    "PHP_PAPER_50",
    "PHP_PAPER_100",
    "PHP_PAPER_200",
    "PHP_PAPER_500",
    "PHP_PAPER_1000",
    "PHP_POLYMER_50",
    "PHP_POLYMER_100",
    "PHP_POLYMER_500",
    "PHP_POLYMER_1000"
]

PHP_COIN_CLASSES = [
    "PHP_COIN_1_PISO",
    "PHP_COIN_5_PISO",
    "PHP_COIN_10_PISO",
    "PHP_COIN_20_PISO",
    "PHP_COIN_025_SENTIMO"
]

INR_BANKNOTE_CLASSES = [
    "INR_10", "INR_20", "INR_50", "INR_100", "INR_200", "INR_500"
]

INR_COIN_CLASSES = [
    "INR_1_COIN", "INR_2_COIN", "INR_5_COIN", "INR_10_COIN"
]

INR_VALUES = {
    "INR_10": 10, "INR_20": 20, "INR_50": 50, "INR_100": 100, "INR_200": 200, "INR_500": 500,
    "INR_1_COIN": 1, "INR_2_COIN": 2, "INR_5_COIN": 5, "INR_10_COIN": 10
}

PHP_VALUES = {
    "PHP_PAPER_20": 20,
    "PHP_PAPER_50": 50,
    "PHP_PAPER_100": 100,
    "PHP_PAPER_200": 200,
    "PHP_PAPER_500": 500,
    "PHP_PAPER_1000": 1000,
    "PHP_POLYMER_50": 50,
    "PHP_POLYMER_100": 100,
    "PHP_POLYMER_500": 500,
    "PHP_POLYMER_1000": 1000,
    "PHP_COIN_1_PISO": 1,
    "PHP_COIN_5_PISO": 5,
    "PHP_COIN_10_PISO": 10,
    "PHP_COIN_20_PISO": 20,
    "PHP_COIN_025_SENTIMO": 0.25,
}

# Cebuano speech naming dictionary
CEBUANO_NAMES = {
    "PHP_PAPER_20": "kawhaan ka piso nga papel",
    "PHP_PAPER_50": "kalim-an ka piso nga papel",
    "PHP_PAPER_100": "usa ka gatos ka piso nga papel",
    "PHP_PAPER_200": "duha ka gatos ka piso nga papel",
    "PHP_PAPER_500": "lima ka gatos ka piso nga papel",
    "PHP_PAPER_1000": "usa ka libo ka piso nga papel",
    "PHP_POLYMER_50": "kalim-an ka piso nga polymer nga papel",
    "PHP_POLYMER_100": "usa ka gatos ka piso nga polymer nga papel",
    "PHP_POLYMER_500": "lima ka gatos ka piso nga polymer nga papel",
    "PHP_POLYMER_1000": "usa ka libo ka piso nga polymer nga papel",
    "PHP_COIN_1_PISO": "usa ka piso nga sensilyo",
    "PHP_COIN_5_PISO": "lima ka piso nga sensilyo",
    "PHP_COIN_10_PISO": "napulo ka piso nga sensilyo",
    "PHP_COIN_20_PISO": "kawhaan ka piso nga sensilyo",
    "PHP_COIN_025_SENTIMO": "kawhaan ug lima ka sentimo nga sensilyo",
}

def preprocess(img, input_size=640):
    orig_w, orig_h = img.size
    scale = min(input_size / orig_w, input_size / orig_h)
    new_w = int(orig_w * scale)
    new_h = int(orig_h * scale)
    
    resized = img.resize((new_w, new_h), Image.Resampling.BILINEAR)
    canvas = Image.new("RGB", (input_size, input_size), (114, 114, 114))
    pad_x = (input_size - new_w) // 2
    pad_y = (input_size - new_h) // 2
    canvas.paste(resized, (pad_x, pad_y))
    
    arr = np.array(canvas, dtype=np.float32) / 255.0
    arr = np.transpose(arr, (2, 0, 1))  # HWC to CHW
    arr = np.expand_dims(arr, axis=0)   # BCHW
    return arr, scale, pad_x, pad_y

def iou(box1, box2):
    x1 = max(box1[0], box2[0])
    y1 = max(box1[1], box2[1])
    x2 = min(box1[2], box2[2])
    y2 = min(box1[3], box2[3])
    inter = max(0.0, x2 - x1) * max(0.0, y2 - y1)
    a1 = (box1[2] - box1[0]) * (box1[3] - box1[1])
    a2 = (box2[2] - box2[0]) * (box2[3] - box2[1])
    union = a1 + a2 - inter
    return inter / (union + 1e-6) if union > 0 else 0.0

def run_yolo_onnx(session, class_names, img, conf_threshold=0.25, iou_threshold=0.45):
    input_data, scale, pad_x, pad_y = preprocess(img)
    input_name = session.get_inputs()[0].name
    outputs = session.run(None, {input_name: input_data})
    raw = outputs[0][0]  # shape: [4 + num_classes, 8400]
    
    num_classes = len(class_names)
    boxes = []
    scores = []
    class_ids = []
    top2_class_ids = []
    margins = []
    
    for a in range(raw.shape[1]):
        class_probs = raw[4:4+num_classes, a]
        sorted_indices = np.argsort(class_probs)[::-1]
        top1_idx = sorted_indices[0]
        top1_score = float(class_probs[top1_idx])
        top2_score = float(class_probs[sorted_indices[1]]) if num_classes > 1 else 0.0
        
        if top1_score >= conf_threshold:
            cx = float(raw[0, a])
            cy = float(raw[1, a])
            w = float(raw[2, a])
            h = float(raw[3, a])
            
            orig_cx = (cx - pad_x) / scale
            orig_cy = (cy - pad_y) / scale
            orig_w = w / scale
            orig_h = h / scale
            
            x1 = max(0.0, orig_cx - orig_w / 2.0)
            y1 = max(0.0, orig_cy - orig_h / 2.0)
            x2 = min(img.width, orig_cx + orig_w / 2.0)
            y2 = min(img.height, orig_cy + orig_h / 2.0)
            
            boxes.append([x1, y1, x2, y2])
            scores.append(top1_score)
            class_ids.append(top1_idx)
            top2_class_ids.append(sorted_indices[1] if num_classes > 1 else -1)
            margins.append(top1_score - top2_score)
            
    if not boxes:
        return []
        
    order = np.argsort(scores)[::-1]
    keep = []
    while len(order) > 0:
        idx = order[0]
        keep.append(idx)
        if len(order) == 1:
            break
        ious = np.array([iou(boxes[idx], boxes[o]) for o in order[1:]])
        inds = np.where(ious <= iou_threshold)[0]
        order = order[inds + 1]
        
    detections = []
    for k in keep:
        cid = class_ids[k]
        detections.append({
            'class_id': cid,
            'class_name': class_names[cid],
            'confidence': scores[k],
            'margin': margins[k],
            'box': boxes[k]
        })
    return detections

def test_all():
    php_note_model = 'assets/models/currency/philippines/philippine_banknote_yolov8n.onnx'
    php_coin_model = 'assets/models/currency/philippines/philippine_coin_yolov8n.onnx'
    
    print("=" * 70)
    print("SANETRA INDUSTRIAL CURRENCY RECOGNITION & DENOMINATION BENCHMARK")
    print(f"Banknote ONNX Model: {php_note_model}")
    print(f"Coin ONNX Model:     {php_coin_model}")
    print("=" * 70)
    
    note_session = ort.InferenceSession(php_note_model, providers=['CPUExecutionProvider'])
    coin_session = ort.InferenceSession(php_coin_model, providers=['CPUExecutionProvider'])
    
    test_cases = [
        ('1. Real Multi-Currency Mix (Notes + Coins photo)', 'test_images/online/php_mixed_notes_coins.jpg', 0.25, 0.28),
        ('2. Official ₱1000 Polymer Banknote (FPPBS)', 'test_images/online/polymer_1000_obv.jpg', 0.20, 0.28),
        ('3. Official ₱500 Polymer Banknote (FPPBS)', 'test_images/online/polymer_500_obv.jpg', 0.20, 0.28),
        ('4. Official ₱100 Polymer Banknote (FPPBS)', 'test_images/online/polymer_100_obv.jpg', 0.20, 0.28),
        ('5. Official ₱50 Polymer Banknote (FPPBS)', 'test_images/online/polymer_50_obv.jpg', 0.20, 0.28),
        ('6. Official ₱1000 Paper Banknote (NGC)', 'test_images/online/ngc_1000_obv.jpg', 0.20, 0.28),
        ('7. Official ₱500 Paper Banknote (NGC)', 'test_images/online/ngc_500_obv.jpg', 0.20, 0.28),
        ('8. Official ₱100 Paper Banknote (NGC)', 'test_images/online/ngc_100_obv.jpg', 0.20, 0.28),
        ('9. Official ₱50 Paper Banknote (NGC)', 'test_images/online/ngc_50_obv.jpg', 0.20, 0.28),
        ('10. Official ₱20 Paper Banknote (NGC)', 'test_images/online/ngc_20_obv.jpg', 0.20, 0.28),
        ('11. Full NGC Series Collection (Multiple Notes)', 'test_images/online/ngc_all_series.png', 0.20, 0.28),
    ]
    
    os.makedirs('test_images/annotated', exist_ok=True)
    
    for title, img_path, note_thr, coin_thr in test_cases:
        if not os.path.exists(img_path):
            print(f"[SKIP] {img_path} not found.")
            continue
            
        print(f"\n>>> TEST: {title}")
        print(f"    File: {img_path}")
        img = Image.open(img_path).convert('RGB')
        w, h = img.size
        print(f"    Dimensions: {w} x {h} px")
        
        note_dets = run_yolo_onnx(note_session, PHP_BANKNOTE_CLASSES, img, conf_threshold=note_thr)
        coin_dets = run_yolo_onnx(coin_session, PHP_COIN_CLASSES, img, conf_threshold=coin_thr)
        
        all_dets = []
        for d in note_dets:
            d['type'] = 'banknote'
            d['value'] = PHP_VALUES.get(d['class_name'], 0)
            d['cebuano'] = CEBUANO_NAMES.get(d['class_name'], '')
            all_dets.append(d)
        for d in coin_dets:
            d['type'] = 'coin'
            d['value'] = PHP_VALUES.get(d['class_name'], 0)
            d['cebuano'] = CEBUANO_NAMES.get(d['class_name'], '')
            all_dets.append(d)
            
        print(f"    Detections ({len(all_dets)}):")
        total_piso = 0.0
        spoken_parts = []
        for i, d in enumerate(all_dets, 1):
            box_str = f"[{d['box'][0]:.0f}, {d['box'][1]:.0f}, {d['box'][2]:.0f}, {d['box'][3]:.0f}]"
            print(f"      #{i} {d['class_name']} ({d['type']}): conf={d['confidence']:.2f}, margin={d['margin']:.2f}, ₱{d['value']} | {d['cebuano']}")
            total_piso += d['value']
            spoken_parts.append(d['cebuano'])
            
        print(f"    ==> CONFIRMED DENOMINATED TOTAL: ₱{total_piso:g} PHP")
        if spoken_parts:
            print(f"    ==> BISAYA ANNOUNCEMENT: '{', '.join(spoken_parts)}. Kinatibuk-an, {total_piso:g} ka piso.'")
        else:
            print(f"    ==> BISAYA ANNOUNCEMENT: 'Walay kwarta sa Pilipinas nga nakita. Palihug ipaduol pa gamay.'")
            
        draw = ImageDraw.Draw(img)
        for d in all_dets:
            b = d['box']
            color = (0, 255, 0) if d['type'] == 'banknote' else (255, 215, 0)
            draw.rectangle(b, outline=color, width=4)
            label = f"{d['class_name']} ({d['confidence']:.2f})"
            draw.text((b[0] + 5, b[1] + 5), label, fill=color)
            
        save_path = os.path.join('test_images/annotated', os.path.basename(img_path))
        img.save(save_path)
        print(f"    Visualization: file:///{os.path.abspath(save_path).replace(chr(92), '/')}")

    # Indian Currency Candidate Benchmark
    inr_note_model = 'assets/models/currency/candidates/indian_banknote_phase4l_candidate.onnx'
    inr_coin_model = 'assets/models/currency/candidates/indian_coin_phase4n_candidate.onnx'
    if os.path.exists(inr_note_model) and os.path.exists(inr_coin_model):
        print("\n" + "=" * 70)
        print("INDIAN CURRENCY CANDIDATE RECOGNITION BENCHMARK")
        print(f"Banknote ONNX Model: {inr_note_model}")
        print(f"Coin ONNX Model:     {inr_coin_model}")
        print("=" * 70)
        inr_note_sess = ort.InferenceSession(inr_note_model, providers=['CPUExecutionProvider'])
        inr_coin_sess = ort.InferenceSession(inr_coin_model, providers=['CPUExecutionProvider'])
        
        inr_test_images = [
            ('Indian Banknote Test Image', 'assets/test_images/test_currency_valid.jpg'),
            ('Indian Currency Test Image Fixed', 'assets/test_images/test_currency_fixed.jpg')
        ]
        for title, img_path in inr_test_images:
            if not os.path.exists(img_path):
                continue
            print(f"\n>>> TEST: {title}")
            print(f"    File: {img_path}")
            img = Image.open(img_path).convert('RGB')
            w, h = img.size
            print(f"    Dimensions: {w} x {h} px")
            note_dets = run_yolo_onnx(inr_note_sess, INR_BANKNOTE_CLASSES, img, conf_threshold=0.25)
            coin_dets = run_yolo_onnx(inr_coin_sess, INR_COIN_CLASSES, img, conf_threshold=0.28)
            all_dets = []
            for d in note_dets:
                d['type'] = 'banknote'
                d['value'] = INR_VALUES.get(d['class_name'], 0)
                all_dets.append(d)
            for d in coin_dets:
                d['type'] = 'coin'
                d['value'] = INR_VALUES.get(d['class_name'], 0)
                all_dets.append(d)
            print(f"    Detections ({len(all_dets)}):")
            total_inr = 0
            for i, d in enumerate(all_dets, 1):
                box_str = f"[{d['box'][0]:.0f}, {d['box'][1]:.0f}, {d['box'][2]:.0f}, {d['box'][3]:.0f}]"
                print(f"      #{i} {d['class_name']} ({d['type']}): conf={d['confidence']:.2f}, margin={d['margin']:.2f}, ₹{d['value']}")
                total_inr += d['value']
            print(f"    ==> CONFIRMED DENOMINATED TOTAL: ₹{total_inr} INR")

if __name__ == '__main__':
    test_all()
