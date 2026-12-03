mkdir -p /opt/fcam-rebuilt/scripts/r77
cat > /opt/fcam-rebuilt/scripts/r77/r77a_patch.py <<'R77P1'
# patch_core — inti patch R77-a (diuji lokal sebelum dikirim ke Esyer)
# Filosofi: BUKTI-DULU-BATAL-TOTAL. Semua operasi diverifikasi dulu di memori;
# satu saja gagal -> TIDAK ADA berkas yang ditulis.
import sys, pathlib

SRC = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '/opt/fcam-rebuilt/src')

files = {}   # relpath -> isi (string, dimodifikasi di memori)
errors = []
applied = []  # catatan operasi sukses (untuk log)

def F(rel):
    if rel not in files:
        p = SRC / rel
        if not p.is_file():
            errors.append(f'{rel}: berkas tidak ada'); return ''
        files[rel] = p.read_text(encoding='utf-8')
    return files[rel]

def brief(s):
    s = s.strip().splitlines()[0] if s.strip() else '(kosong)'
    return s[:78]

# ---------- 1) operasi pas-persis: old harus muncul TEPAT 1x ----------
def exact(rel, old, new, tag):
    s = F(rel)
    if s == '': return
    n = s.count(old)
    if n != 1:
        errors.append(f'[{tag}] {rel}: pola muncul {n}x (harus 1x): {brief(old)!r}')
        return
    files[rel] = s.replace(old, new)
    applied.append(f'[{tag}] {rel}: ok')

# ---------- 2) ganti substring unik (indentasi tak diketahui) ----------
def line_sub(rel, needle_sub, new_sub, tag):
    s = F(rel)
    if s == '': return
    n = s.count(needle_sub)
    if n != 1:
        errors.append(f'[{tag}] {rel}: substring muncul {n}x (harus 1x): {needle_sub[:70]!r}')
        return
    files[rel] = s.replace(needle_sub, new_sub)
    applied.append(f'[{tag}] {rel}: ok')

# ---------- 3) ganti satu baris penuh, padanan strip(), indentasi dipertahankan ----------
def replace_line(rel, needle_stripped, new_stripped, tag):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    hit = [i for i, l in enumerate(lines) if l.strip() == needle_stripped]
    if len(hit) != 1:
        errors.append(f'[{tag}] {rel}: baris ditemukan {len(hit)}x (harus 1x): {needle_stripped[:70]!r}')
        return
    i = hit[0]
    ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    lines[i] = ind + new_stripped
    files[rel] = '\n'.join(lines)
    applied.append(f'[{tag}] {rel}: ok (baris {i+1})')

# ---------- 4) sisip baris setelah baris ber-strip tertentu ----------
def insert_after(rel, needle_stripped, new_lines_stripped, extra_indent=0, tag=''):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    hit = [i for i, l in enumerate(lines) if l.strip() == needle_stripped]
    if len(hit) != 1:
        errors.append(f'[{tag}] {rel}: baris anchor {len(hit)}x (harus 1x): {needle_stripped[:70]!r}')
        return
    i = hit[0]
    ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())] + ' ' * extra_indent
    ins = [(ind + nl) if nl else '' for nl in new_lines_stripped]
    lines[i+1:i+1] = ins
    files[rel] = '\n'.join(lines)
    applied.append(f'[{tag}] {rel}: ok (sisip {len(ins)} baris setelah baris {i+1})')

# ---------- 5) ganti BLOK baris: start..end (strip-match), interior diverifikasi ----------
def replace_block(rel, start_stripped, end_stripped, expect_stripped, new_text, tag):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    st = [i for i, l in enumerate(lines) if l.strip() == start_stripped]
    if len(st) != 1:
        errors.append(f'[{tag}] {rel}: awal blok {len(st)}x (harus 1x): {start_stripped[:70]!r}')
        return
    i = st[0]; j = None
    for k in range(i + 1, len(lines)):
        if lines[k].strip() == end_stripped: j = k; break
    if j is None:
        errors.append(f'[{tag}] {rel}: akhir blok tidak ketemu: {end_stripped[:50]!r}')
        return
    got = [l.strip() for l in lines[i:j+1]]
    if got != expect_stripped:
        errors.append(f'[{tag}] {rel}: isi blok (baris {i+1}-{j+1}) TIDAK cocok bukti — batal.')
        for a, b in zip(got, expect_stripped):
            if a != b:
                errors.append(f'    dipunyai : {a[:90]!r}')
                errors.append(f'    diharap  : {b[:90]!r}')
                break
        return
    ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    new_lines = [(ind + nl) if nl else '' for nl in new_text.split('\n')]
    files[rel] = '\n'.join(lines[:i] + new_lines + lines[j+1:])
    applied.append(f'[{tag}] {rel}: ok (blok {i+1}-{j+1} -> {len(new_lines)} baris)')

# ---------- 6) cari baris ber-strip, lalu cari ")}" berikutnya, sisip setelahnya ----------
def insert_after_blockend(rel, anchor_stripped, new_lines_stripped, tag):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    hit = [i for i, l in enumerate(lines) if l.strip() == anchor_stripped]
    if len(hit) != 1:
        errors.append(f'[{tag}] {rel}: anchor {len(hit)}x: {anchor_stripped[:60]!r}')
        return
    i = hit[0]; j = None
    for k in range(i + 1, min(i + 9, len(lines))):
        if lines[k].strip() == ')}': j = k; break
    if j is None:
        errors.append(f'[{tag}] {rel}: penutup ")}})" blok tidak ketemu setelah baris {i+1}')
        return
    ind = lines[j][:len(lines[j]) - len(lines[j].lstrip())]  # indent baris ")}" = level pernyataan
    ins = [(ind + nl) if nl else '' for nl in new_lines_stripped]
    lines[j+1:j+1] = ins
    files[rel] = '\n'.join(lines)
    applied.append(f'[{tag}] {rel}: ok (sisip setelah baris {j+1})')

R77P1