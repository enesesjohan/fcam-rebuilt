-- R40: profil kompresi video A/B/C per workspace (batas atas perangkat staf).
-- A = seimbang (bawaan), B = kualitas, C = hemat kuota. Admin menetapkan batas
-- atas per workspace; perangkat staf memilih profil sederajat atau di bawahnya.
ALTER TABLE accounts ADD COLUMN video_profile TEXT NOT NULL DEFAULT 'a'
  CHECK (video_profile IN ('a','b','c'));
