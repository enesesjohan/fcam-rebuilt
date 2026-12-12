// R62: uji keyboard dalam aplikasi — fungsi murni (papan, sisip/hapus, shift,
// layout, maxLength, saringan PIN) + pasang/fokus pada dokumen palsu.
import { describe, expect, it } from 'vitest';
import {
  PIN_CHARSET, applyShift, backspace, cycleShift, fieldKind, initialShift,
  insertText, installKbd, isTextArea, isTextEntryEl, layoutLabel, nextLayout,
  pinRows, shiftLabel, textRows,
} from '../src/lib/kbd';

/** Elemen palsu: atribut + anak + listener (cukup utk jalur pasang/fokus). */
function elemPalsu(tag: string, attrs: Record<string, any> = {}) {
  const el: any = {
    tagName: tag, nodeType: 1, children: [], attrs: { ...attrs }, dataset: {}, listeners: {},
    type: attrs.type, inputMode: attrs.inputmode ?? attrs.inputMode,
    autocapitalize: attrs.autocapitalize, value: attrs.value ?? '',
    selectionStart: null, selectionEnd: null, maxLength: attrs.maxLength ?? -1,
    readOnly: !!attrs.readOnly, disabled: !!attrs.disabled, _ortu: null,
    setAttribute(k: string, v: any) { this.attrs[k] = String(v); },
    getAttribute(k: string) { return k in this.attrs ? this.attrs[k] : null; },
    removeAttribute(k: string) { delete this.attrs[k]; },
    addEventListener(t: string, fn: any) { (this.listeners[t] ??= []).push(fn); },
    removeEventListener() { /* tak dipakai uji */ },
    dispatchEvent() { return true; },
    appendChild(c: any) { c._ortu = this; this.children.push(c); return c; },
    removeChild(c: any) { this.children = this.children.filter((x: any) => x !== c); return c; },
    get firstChild() { return this.children[0] ?? null; },
    get parentNode() { return this._ortu; },
  };
  return el;
}

/** Dokumen palsu pencatat listener; coarse = perangkat sentuh atau bukan. */
function docPalsu(coarse = true) {
  const map = new Map<string, Array<{ fn: any; opt: any }>>();
  const body = elemPalsu('BODY');
  const doc: any = {
    body,
    defaultView: { matchMedia: () => ({ matches: coarse }), navigator: {} },
    addEventListener(t: string, fn: any, opt?: any) { (map.get(t) ?? map.set(t, []).get(t)!).push({ fn, opt }); },
    removeEventListener(t: string, fn: any) { const l = map.get(t); if (l) map.set(t, l.filter((x) => x.fn !== fn)); },
    panggil(t: string, ev: any) { for (const { fn } of [...(map.get(t) ?? [])]) fn(ev); },
    jumlah(t: string) { return (map.get(t) ?? []).length; },
    createElement: (tag: string) => elemPalsu(tag),
  };
  return doc;
}

describe('R62 kbd — kolom isian & jenis papan', () => {
  it('isTextEntryEl: textarea & input teks ya; checkbox/radio/file/range/hidden/button/select tidak', () => {
    expect(isTextEntryEl({ tagName: 'textarea' })).toBe(true);
    expect(isTextEntryEl({ tagName: 'input', type: 'text' })).toBe(true);
    expect(isTextEntryEl({ tagName: 'input', type: 'password' })).toBe(true);
    expect(isTextEntryEl({ tagName: 'input' })).toBe(true); // tanpa type = text
    for (const t of ['checkbox', 'radio', 'file', 'range', 'hidden', 'button', 'submit']) {
      expect(isTextEntryEl({ tagName: 'input', type: t })).toBe(false);
    }
    expect(isTextEntryEl({ tagName: 'select' })).toBe(false);
    expect(isTextEntryEl(null)).toBe(false);
  });

  it('fieldKind: numeric/tel/decimal (inputmode atau type) -> papan PIN; lainnya -> TEKS', () => {
    expect(fieldKind({ tagName: 'input', type: 'password', inputMode: 'numeric' })).toBe('pin');
    expect(fieldKind({ tagName: 'input', type: 'text', inputMode: 'numeric' })).toBe('pin');
    expect(fieldKind({ tagName: 'input', type: 'tel' })).toBe('pin');
    expect(fieldKind({ tagName: 'input', type: 'text', inputMode: 'decimal' })).toBe('pin');
    expect(fieldKind({ tagName: 'input', type: 'text' })).toBe('text');
    expect(fieldKind({ tagName: 'input', type: 'password' })).toBe('text');
    expect(fieldKind({ tagName: 'textarea' })).toBe('text');
  });

  it('initialShift: autoCapitalize characters -> kunci besar; lainnya mati', () => {
    expect(initialShift({ autoCapitalize: 'characters' })).toBe('lock');
    expect(initialShift({ autoCapitalize: 'words' })).toBe('off');
    expect(initialShift({})).toBe('off');
  });

  it('isTextArea: TEXTAREA ya, INPUT tidak', () => {
    expect(isTextArea({ tagName: 'textarea' })).toBe(true);
    expect(isTextArea({ tagName: 'input' })).toBe(false);
  });
});

describe('R62 kbd — sunting nilai (murni)', () => {
  it('insertText: sisip di tengah pada posisi caret', () => {
    const r = insertText('halo', { start: 4, end: 4 }, '!');
    expect(r).toEqual({ value: 'halo!', caret: 5 });
    const r2 = insertText('halo', { start: 2, end: 2 }, 'XX');
    expect(r2).toEqual({ value: 'haXXlo', caret: 4 });
  });

  it('insertText: mengganti seleksi', () => {
    const r = insertText('abcdef', { start: 2, end: 4 }, 'XYZ');
    expect(r).toEqual({ value: 'abXYZef', caret: 5 });
  });

  it('insertText: maxLength dihormati — sisipan dipotong agar pas, penuh = no-op', () => {
    // masih ada ruang 2 -> 'cdef' dipotong jadi 'cd'
    expect(insertText('ab', { start: 2, end: 2 }, 'cdef', { max: 4 })).toEqual({ value: 'abcd', caret: 4 });
    expect(insertText('ab', { start: 2, end: 2 }, 'cd', { max: 4 })).toEqual({ value: 'abcd', caret: 4 });
    // penuh total -> no-op
    expect(insertText('abcd', { start: 4, end: 4 }, 'e', { max: 4 })).toEqual({ value: 'abcd', caret: 4 });
    // ganti seleksi dibatasi total: kepala+sisip+ekor <= max
    // muat = 8-2-2 = 4 -> 'XYZW' utuh
    expect(insertText('abcdef', { start: 2, end: 4 }, 'XYZW', { max: 8 })).toEqual({ value: 'abXYZWef', caret: 6 });
    // muat = 7-2-2 = 3 -> 'XYZW' dipotong jadi 'XYZ'
    expect(insertText('abcdef', { start: 2, end: 4 }, 'XYZW', { max: 7 })).toEqual({ value: 'abXYZef', caret: 5 });
  });

  it('insertText: saringan charset papan PIN membuang selain [0-9.]', () => {
    expect(insertText('', { start: 0, end: 0 }, 'a1b2', { charset: PIN_CHARSET })).toEqual({ value: '12', caret: 2 });
    expect(insertText('1', { start: 1, end: 1 }, 'x', { charset: PIN_CHARSET })).toEqual({ value: '1', caret: 1 });
  });

  it('insertText: tanpa max = tak terbatas', () => {
    expect(insertText('', { start: 0, end: 0 }, 'abcdef')).toEqual({ value: 'abcdef', caret: 6 });
  });

  it('backspace: hapus kiri caret; di awal = no-op; seleksi terhapus utuh', () => {
    expect(backspace('halo', { start: 2, end: 2 })).toEqual({ value: 'hlo', caret: 1 });
    expect(backspace('halo', { start: 0, end: 0 })).toEqual({ value: 'halo', caret: 0 });
    expect(backspace('abcdef', { start: 2, end: 5 })).toEqual({ value: 'abf', caret: 2 });
  });
});

describe('R62 kbd — shift & layout (murni)', () => {
  it('cycleShift: mati -> sekali -> kunci -> mati', () => {
    expect(cycleShift('off')).toBe('once');
    expect(cycleShift('once')).toBe('lock');
    expect(cycleShift('lock')).toBe('off');
  });

  it('applyShift: sekali = besar lalu balik mati; kunci = besar tetap; mati = kecil', () => {
    expect(applyShift('a', 'off')).toEqual({ ch: 'a', next: 'off' });
    expect(applyShift('a', 'once')).toEqual({ ch: 'A', next: 'off' });
    expect(applyShift('a', 'lock')).toEqual({ ch: 'A', next: 'lock' });
  });

  it('nextLayout & label: abc -> 123 -> #+= -> abc', () => {
    expect(nextLayout('abc')).toBe('123');
    expect(nextLayout('123')).toBe('sym');
    expect(nextLayout('sym')).toBe('abc');
    expect(layoutLabel('abc')).toBe('ABC');
    expect(layoutLabel('123')).toBe('123');
    expect(layoutLabel('sym')).toBe('#+=');
    expect(shiftLabel('off')).toBe('⇧');
    expect(shiftLabel('once')).toBe('⇧');
    expect(shiftLabel('lock')).toBe('⇪');
  });

  it('textRows abc: 4 baris; QWERTY utuh; geser kiri + hapus kanan; label mengikuti shift', () => {
    const r = textRows('abc', 'off');
    expect(r).toHaveLength(4);
    expect(r[0].keys.map((k) => k.k).join('')).toBe('qwertyuiop');
    expect(r[1].keys.map((k) => k.k).join('')).toBe('asdfghjkl');
    expect(r[2].keys[0].k).toBe('shift');
    expect(r[2].keys[r[2].keys.length - 1].k).toBe('back');
    expect(r[3].keys[0].label).toBe('123'); // pengalih menuju 123
    expect(r[3].keys.map((k) => k.k)).toEqual(['layout', 'space', 'enter', 'done']);
    const kunci = textRows('abc', 'lock');
    expect(kunci[0].keys[0].label).toBe('Q');
    expect(kunci[2].keys[0].label).toBe('⇪');
    const sekali = textRows('abc', 'once');
    expect(sekali[0].keys[0].label).toBe('Q');
    expect(sekali[2].keys[0].label).toBe('⇧');
  });

  it('textRows 123 & sym: baris pertama benar; pengalih menunjuk #+= / ABC', () => {
    const n = textRows('123', 'off');
    expect(n[0].keys.map((k) => k.k).join('')).toBe('1234567890');
    expect(n[3].keys[0].label).toBe('#+=');
    const s = textRows('sym', 'off');
    expect(s[0].keys.map((k) => k.k).join('')).toBe('[]{}#%*+=_');
    expect(s[3].keys[0].label).toBe('ABC');
  });

  it('pinRows: 5 baris (4 angka besar + baris aksi); kunci 1..9 . 0 hapus; ↵+Selesai', () => {
    const r = pinRows();
    expect(r).toHaveLength(5);
    expect(r[0].cls).toBe('pinr');
    expect(r[0].keys.map((k) => k.k)).toEqual(['1', '2', '3']);
    expect(r[1].keys.map((k) => k.k)).toEqual(['4', '5', '6']);
    expect(r[2].keys.map((k) => k.k)).toEqual(['7', '8', '9']);
    expect(r[3].keys.map((k) => k.k)).toEqual(['.', '0', 'back']);
    expect(r[4].keys.map((k) => k.k)).toEqual(['enter', 'done']);
    expect(r[4].cls).toBeUndefined();
  });
});

describe('R62 kbd — pasang & fokus (dokumen palsu)', () => {
  it('PC (pointer coarse = false): lengang — nol listener, nol papan', () => {
    const d = docPalsu(false);
    installKbd(d);
    expect(d.jumlah('focusin')).toBe(0);
    expect(d.jumlah('focusout')).toBe(0);
    expect(d.body.children).toHaveLength(0);
  });

  it('memasang focusin + focusout (capture) sekali; idempoten', () => {
    const d = docPalsu();
    installKbd(d);
    installKbd(d); // kedua = no-op
    expect(d.jumlah('focusin')).toBe(1);
    expect(d.jumlah('focusout')).toBe(1);
  });

  it('fokus input teks: inputmode=none (asli disimpan), papan TEKS muncul 4 baris', () => {
    const d = docPalsu();
    installKbd(d);
    const inp = elemPalsu('input', { type: 'text' });
    d.panggil('focusin', { target: inp });
    expect(inp.attrs.inputmode).toBe('none');
    expect(inp.attrs['data-kbd-om']).toBe('text');
    const papan = d.body.children[0];
    expect(papan.attrs.hidden).toBeUndefined();
    const kisi = papan.children[0];
    expect(kisi.children).toHaveLength(4);
    expect(kisi.children[0].children[0].dataset.k).toBe('q');
  });

  it('fokus input teks yang PUNYA inputmode asli: asli tersimpan apa adanya', () => {
    const d = docPalsu();
    installKbd(d);
    const inp = elemPalsu('input', { type: 'text', inputmode: 'text' });
    d.panggil('focusin', { target: inp });
    expect(inp.attrs['data-kbd-om']).toBe('text');
  });

  it('fokus kolom PIN (password+numeric): papan PIN 5 baris, tombol pertama "1"', () => {
    const d = docPalsu();
    installKbd(d);
    const inp = elemPalsu('input', { type: 'password', inputmode: 'numeric' });
    d.panggil('focusin', { target: inp });
    expect(inp.attrs['data-kbd-om']).toBe('numeric');
    const kisi = d.body.children[0].children[0];
    expect(kisi.children).toHaveLength(5);
    expect(kisi.children[0].children[0].dataset.k).toBe('1');
  });

  it('autoCapitalize=characters: mulai terkunci besar (label ⇪, huruf kapital)', () => {
    const d = docPalsu();
    installKbd(d);
    const inp = elemPalsu('input', { type: 'text', autocapitalize: 'characters' });
    d.panggil('focusin', { target: inp });
    const kisi = d.body.children[0].children[0];
    expect(kisi.children[0].children[0].textContent).toBe('Q');
    expect(kisi.children[2].children[0].textContent).toBe('⇪');
  });

  it('fokus checkbox / input readOnly: papan TIDAK dibuat', () => {
    const d = docPalsu();
    installKbd(d);
    d.panggil('focusin', { target: elemPalsu('input', { type: 'checkbox' }) });
    d.panggil('focusin', { target: elemPalsu('input', { type: 'text', readOnly: true }) });
    expect(d.body.children).toHaveLength(0);
  });

  it('fokus pergi (relatedTarget null): papan sembunyi', () => {
    const d = docPalsu();
    installKbd(d);
    const inp = elemPalsu('input', { type: 'text' });
    d.panggil('focusin', { target: inp });
    const papan = d.body.children[0];
    d.panggil('focusout', { target: inp, relatedTarget: null });
    expect(papan.attrs.hidden).toBe('');
  });

  it('fokus pindah antar kolom: tetap terbuka (focusout diabaikan, focusin mengikat ulang)', () => {
    const d = docPalsu();
    installKbd(d);
    const a = elemPalsu('input', { type: 'text' });
    const b = elemPalsu('input', { type: 'password', inputmode: 'numeric' });
    d.panggil('focusin', { target: a });
    const papan = d.body.children[0];
    d.panggil('focusout', { target: a, relatedTarget: b });
    expect(papan.attrs.hidden).toBeUndefined();
    d.panggil('focusin', { target: b });
    expect(papan.attrs.hidden).toBeUndefined();
    expect(papan.children[0].children).toHaveLength(5); // berganti jadi papan PIN
  });

  it('fokus pindah ke non-kolom (tombol): papan sembunyi', () => {
    const d = docPalsu();
    installKbd(d);
    d.panggil('focusin', { target: elemPalsu('input', { type: 'text' }) });
    const papan = d.body.children[0];
    d.panggil('focusin', { target: elemPalsu('button') });
    expect(papan.attrs.hidden).toBe('');
  });

  it('bongkar: listener lepas & papan dihapus dari body', () => {
    const d = docPalsu();
    const lepas = installKbd(d);
    const inp = elemPalsu('input', { type: 'text' });
    d.panggil('focusin', { target: inp });
    expect(d.body.children).toHaveLength(1);
    lepas();
    expect(d.jumlah('focusin')).toBe(0);
    expect(d.jumlah('focusout')).toBe(0);
    expect(d.body.children).toHaveLength(0);
    // pasang ulang setelah bongkar = boleh (idempoten per-dokumen direset)
    installKbd(d);
    expect(d.jumlah('focusin')).toBe(1);
  });
});
