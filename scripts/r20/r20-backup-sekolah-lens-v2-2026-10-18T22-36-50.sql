PRAGMA defer_foreign_keys=TRUE;
CREATE TABLE d1_migrations(
		id         INTEGER PRIMARY KEY AUTOINCREMENT,
		name       TEXT UNIQUE,
		applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL
);
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(1,'0001_init.sql','2026-10-16 03:00:35');
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(2,'0002_admin.sql','2026-10-16 03:00:35');
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(3,'0003_projects.sql','2026-10-16 03:00:35');
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(4,'0004_shutter.sql','2026-10-16 03:00:36');
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(5,'0005_branding.sql','2026-10-16 03:00:36');
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(6,'0006_compression.sql','2026-10-17 00:42:34');
INSERT INTO "d1_migrations" ("id","name","applied_at") VALUES(7,'0007_r17_share_albums.sql','2026-10-18 06:55:02');
CREATE TABLE accounts (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  pin_hash TEXT NOT NULL,
  pin_salt TEXT NOT NULL,
  pin_iterations INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','locked')),
  quota_bytes INTEGER NOT NULL DEFAULT 1000000000,
  used_bytes INTEGER NOT NULL DEFAULT 0 CHECK (used_bytes >= 0),
  reserved_bytes INTEGER NOT NULL DEFAULT 0 CHECK (reserved_bytes >= 0),
  created_at INTEGER NOT NULL, compression_level TEXT NOT NULL DEFAULT 'medium'
  CHECK (compression_level IN ('original','low','medium','high','extreme')),
  CHECK (used_bytes + reserved_bytes <= quota_bytes)
);
INSERT INTO "accounts" ("id","code","name","pin_hash","pin_salt","pin_iterations","status","quota_bytes","used_bytes","reserved_bytes","created_at","compression_level") VALUES('d34f6abe-03be-45c1-8362-b1ca2783d282','Z39NDKER','Sditalf','7914eee7f832b5df721ca3e33c0b7bdb2cadb1113d6356404892dc2d9be8d5ae','50d09467203156d7dea6de818c26c2c0',100000,'active',1000000000,9508754,0,1791864585562,'medium');
INSERT INTO "accounts" ("id","code","name","pin_hash","pin_salt","pin_iterations","status","quota_bytes","used_bytes","reserved_bytes","created_at","compression_level") VALUES('cf9df948-7d61-428b-a8f5-035e0f5820ab','6Y6EBGNN','wandika','325d41c3ce2270a8b2401c4e20ffd5bc510e3086bf8a2e038979cb14674037f7','d9e3887bc741d8392ee0987509bb1512',100000,'active',1000000000,1279601,0,1791897080819,'medium');
CREATE TABLE sessions (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('e1ba9db891aebbc9e5e8dc7b3d5ef651de29655c4bc1324103613508edd73f3a','d34f6abe-03be-45c1-8362-b1ca2783d282',1791864585587,1794456585587);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('02cd52f00af0b78e49c5d782810767169ee535d7d669197b9c3b09091cfa0d52','d34f6abe-03be-45c1-8362-b1ca2783d282',1791864836893,1794456836893);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('43125102ec632ddc3b6a2c084a3049a0b0c010b32c32316c5c83f60b484dee25','cf9df948-7d61-428b-a8f5-035e0f5820ab',1791897116166,1794489116166);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('0fb065b2c6c70d488f9f0f9fe37521c96528605af6a9234a8b754b367a7b5d06','d34f6abe-03be-45c1-8362-b1ca2783d282',1791948173633,1794540173633);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('a6b1deed273a072bbfa87bc13b94a94416a99b94e37039ab341fd3c3282b26f6','d34f6abe-03be-45c1-8362-b1ca2783d282',1792147737286,1794739737286);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('c8825dee8eebfff251ea6f19d7fdf3129dd8218e8cb657c85836b79b5b46c262','d34f6abe-03be-45c1-8362-b1ca2783d282',1792148034369,1794740034369);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('284c6b7e6b2b49465d35e74c055fe78b1f59d331e3bf5367a83d0e0b96b327d9','d34f6abe-03be-45c1-8362-b1ca2783d282',1792155180518,1794747180518);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('e1386f97c8affe3e8077e966ae2e0c7b5f705d75890d480c357dc8b86a9d22f7','d34f6abe-03be-45c1-8362-b1ca2783d282',1792196507896,1794788507896);
INSERT INTO "sessions" ("id","account_id","created_at","expires_at") VALUES('254590106b92270b8f501e35735d7640669d3359608e62fc8512e5604b6825d5','d34f6abe-03be-45c1-8362-b1ca2783d282',1792198823903,1794790823903);
CREATE TABLE children (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  class_name TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  UNIQUE (account_id, name_key)
);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('641b8f1f-c802-4ece-86d0-be637ee9e0fe','d34f6abe-03be-45c1-8362-b1ca2783d282','Perpustakaan','perpustakaan','',1791864655435);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c37c084e-0f08-4270-9949-97ddd4c5784b','d34f6abe-03be-45c1-8362-b1ca2783d282','HAMZAH AL FARUQ','hamzah al faruq','KELAS 1A',1791867585685);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('30db4add-4166-442b-bb6b-043374ca6ed9','d34f6abe-03be-45c1-8362-b1ca2783d282','KAYYISA MECCA AR-RASYID','kayyisa mecca ar-rasyid','KELAS 1A',1791867585818);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7eec76ae-3e43-4187-b9d9-9ee278cc7bf3','d34f6abe-03be-45c1-8362-b1ca2783d282','HANAAN ALFARIZKI','hanaan alfarizki','KELAS 1A',1791867585818);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f5396700-6946-4f77-8cfb-501d12bbf34d','d34f6abe-03be-45c1-8362-b1ca2783d282','ARROYAN DYLLAN ALFARIZQI','arroyan dyllan alfarizqi','KELAS 1A',1791867585819);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('fbc18ccf-3a6b-462c-8662-c21453eeec93','d34f6abe-03be-45c1-8362-b1ca2783d282','SHANUM DZAKIYA HANIM','shanum dzakiya hanim','KELAS 1A',1791867585819);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('172c1ad7-8d1f-4832-9ef4-7a6a1e905093','d34f6abe-03be-45c1-8362-b1ca2783d282','FIYADH ATQIYA'' AL KAUTSAR','fiyadh atqiya'' al kautsar','KELAS 1A',1791867585820);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a7a490d0-71ad-46cd-b241-2ff4405f123d','d34f6abe-03be-45c1-8362-b1ca2783d282','AZKIYA ZAHWA ARQI','azkiya zahwa arqi','KELAS 1A',1791867586245);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('68ac019c-2a7d-41d9-a46a-a50ebd622d55','d34f6abe-03be-45c1-8362-b1ca2783d282','KAHYANGAYU GATA PRABARAYI','kahyangayu gata prabarayi','KELAS 2A',1791867586245);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('1929f6aa-fc0e-48b7-b338-a161e3fc24ef','d34f6abe-03be-45c1-8362-b1ca2783d282','ALESHA NAUFALYN AZZAHRA','alesha naufalyn azzahra','KELAS 2A',1791867586246);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('310ea0ae-dfa2-41ea-9283-b9d8ceb6c61a','d34f6abe-03be-45c1-8362-b1ca2783d282','RAINA MAAS ASSYAMSI','raina maas assyamsi','KELAS 1A',1791867586247);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('afa7e03e-1e90-45b0-a8c5-1d1a2d8e66ef','d34f6abe-03be-45c1-8362-b1ca2783d282','ABHICANDRA AL FATIH','abhicandra al fatih','KELAS 2A',1791867586247);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a730eef7-6260-4e54-ac71-099f6abf2df0','d34f6abe-03be-45c1-8362-b1ca2783d282','ADREENA NAYLA AZZAHRA','adreena nayla azzahra','KELAS 2A',1791867586248);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7db0cd51-8601-4265-bfff-f790877f482a','d34f6abe-03be-45c1-8362-b1ca2783d282','FELICIA ANGELIN','felicia angelin','KELAS 1A',1791867586358);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3a91bf00-4eb5-4dd5-a4b0-8c158df25b9d','d34f6abe-03be-45c1-8362-b1ca2783d282','ULINNUHA WILDAN WIDODO','ulinnuha wildan widodo','KELAS 2B',1791867586359);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ffe582e7-ca41-4d90-82d4-dd004abdfd9c','d34f6abe-03be-45c1-8362-b1ca2783d282','MAHIRA YASMINE QURRATA A''YUN','mahira yasmine qurrata a''yun','KELAS 1A',1791867586359);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0fad8a5b-5dc2-482e-8d88-b152eb33fb77','d34f6abe-03be-45c1-8362-b1ca2783d282','YARA FAUZIYAH','yara fauziyah','KELAS 2A',1791867586360);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('190bdd93-a66b-4c64-83f9-2db9c39e1615','d34f6abe-03be-45c1-8362-b1ca2783d282','ALIFAH SYAKIRA SHALIHATUNNISA','alifah syakira shalihatunnisa','KELAS 2B',1791867586360);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4111c49e-7314-4c80-a4b8-7c6cdb76354b','d34f6abe-03be-45c1-8362-b1ca2783d282','TAQIYYA RUMAISHA HISNI','taqiyya rumaisha hisni','KELAS 2B',1791867586361);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('24453cbe-941a-4e77-accc-34bcd807caeb','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD HASBI AL FAQIH','muhammad hasbi al faqih','KELAS 2A',1791867586414);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6ae7e316-4144-4827-b9b1-64235704f72f','d34f6abe-03be-45c1-8362-b1ca2783d282','RAFIQ IRSHAD AL MIFTAH','rafiq irshad al miftah','KELAS 1A',1791867586414);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ae3c26d1-9199-463b-a42e-0988eba969ba','d34f6abe-03be-45c1-8362-b1ca2783d282','ABHIMATA EL FATIH','abhimata el fatih','KELAS 2B',1791867586415);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('d65d77f4-4474-4bea-85f7-f6492a152305','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD FATHAN ARSAD','muhammad fathan arsad','KELAS 2A',1791867586415);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('334114e0-7d70-4471-a427-b883ff907f0e','d34f6abe-03be-45c1-8362-b1ca2783d282','ATHALA KENZO AL ZIDANO','athala kenzo al zidano','KELAS 2A',1791867586415);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('50fb5a46-1ec5-4b7c-ab6d-25776c216c0d','d34f6abe-03be-45c1-8362-b1ca2783d282','ALMAHYRA MISHAEL ADZRA','almahyra mishael adzra','KELAS 2B',1791867586416);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('aad0574b-7641-4cec-8bfc-c47ac181f380','d34f6abe-03be-45c1-8362-b1ca2783d282','ALTHAN ABIZARD TABRANI','althan abizard tabrani','KELAS 2A',1791867586416);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3c2d5bae-83e7-4eda-9532-604cda51f37d','d34f6abe-03be-45c1-8362-b1ca2783d282','HANIFA ROSYIDA AL ZUHDI','hanifa rosyida al zuhdi','KELAS 2A',1791867586417);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('976048ca-76b7-4739-81ca-b205c77878e8','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD ARKA YUDA','muhammad arka yuda','KELAS 2B',1791867586485);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f8866cd3-0ab3-4771-8f4b-75b4247100ad','d34f6abe-03be-45c1-8362-b1ca2783d282','ANINDITA RUMAISHA FATHARANI','anindita rumaisha fatharani','KELAS 2B',1791867586486);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('426cb95e-4174-4e68-b05b-7e9665cf79db','d34f6abe-03be-45c1-8362-b1ca2783d282','HANIFA FATIMATURROHMAH','hanifa fatimaturrohmah','KELAS 2B',1791867586486);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('efe17123-d861-40c7-ba42-159b66bbbd9a','d34f6abe-03be-45c1-8362-b1ca2783d282','REVI THALIA AZZAHRA','revi thalia azzahra','KELAS 2B',1791867586487);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6a39dce5-e3af-4c97-9e27-73328dbbad2d','d34f6abe-03be-45c1-8362-b1ca2783d282','NIDAAN KHOFIYA','nidaan khofiya','KELAS 2A',1791867586487);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('1d06908f-4f02-4ba6-86ec-cd21bc294a87','d34f6abe-03be-45c1-8362-b1ca2783d282','KINARA BRILIAN AZ ZAHRA','kinara brilian az zahra','KELAS 2A',1791867586496);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('97a1af69-a648-46bf-a65b-010de65f48c6','d34f6abe-03be-45c1-8362-b1ca2783d282','AZELEA KHALIQA DZAHIN','azelea khaliqa dzahin','KELAS 2A',1791867586496);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('5e647058-f8de-4fbb-9340-8b04df9e7dc8','d34f6abe-03be-45c1-8362-b1ca2783d282','SULAIMAN RASYID','sulaiman rasyid','KELAS 3A',1791867586497);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6a2cb04d-0710-4ad5-989f-da469c15052e','d34f6abe-03be-45c1-8362-b1ca2783d282','ARKHAN MUHAMMAD','arkhan muhammad','KELAS 2B',1791867586497);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8baa2f5c-0439-4c37-8d52-b98b979861dc','d34f6abe-03be-45c1-8362-b1ca2783d282','MARYAM AMILATUL HAQ','maryam amilatul haq','KELAS 2B',1791867586498);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3ef1da83-8f9d-4a9f-b8b7-f95f091a3a5e','d34f6abe-03be-45c1-8362-b1ca2783d282','AQMAR GHOZI AL FARUQ','aqmar ghozi al faruq','KELAS 2B',1791867586498);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c474ce90-842c-429e-9242-61740f573df8','d34f6abe-03be-45c1-8362-b1ca2783d282','DIRGAHAYU SOFEA NOUREEN','dirgahayu sofea noureen','KELAS 2B',1791867587754);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('78584a5b-d875-47c6-8218-66bf044e8762','d34f6abe-03be-45c1-8362-b1ca2783d282','AISYAH FARIHA SALMA AL FATIH','aisyah fariha salma al fatih','KELAS 2B',1791867587755);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a7c16954-4afd-4461-aa1b-622282734232','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD ALBY NABIHAN','muhammad alby nabihan','KELAS 2A',1791867587755);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('341f8c48-c26f-4e16-a531-0f0defd5ed60','d34f6abe-03be-45c1-8362-b1ca2783d282','ARVINO NAZRIL ROSYAAD','arvino nazril rosyaad','KELAS 2A',1791867587755);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('76953793-db97-4438-8753-b391cd50771a','d34f6abe-03be-45c1-8362-b1ca2783d282','AMARA QAILA MAHREEN','amara qaila mahreen','KELAS 3B',1791867587755);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f5bc02fe-1120-4c43-a590-d581b7d7ad45','d34f6abe-03be-45c1-8362-b1ca2783d282','IRTAZA ARKA BAGUSWARA','irtaza arka baguswara','KELAS 2A',1791867587756);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ba662d91-d9c0-4f4e-b996-3201aeee3740','d34f6abe-03be-45c1-8362-b1ca2783d282','DZAKIYYA ASHFA EL-IRVANY','dzakiyya ashfa el-irvany','KELAS 3A',1791867587965);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ff2e5653-04fe-49c3-a2b3-a19f1fdb676e','d34f6abe-03be-45c1-8362-b1ca2783d282','ROYYAN DHISCA ADHIYASTA','royyan dhisca adhiyasta','KELAS 2B',1791867587965);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('05dfd8ca-a2ee-4c86-8dfb-7a22a62b9ac0','d34f6abe-03be-45c1-8362-b1ca2783d282','NAZWA APRILIA ARDIANSYAH','nazwa aprilia ardiansyah','KELAS 3A',1791867587966);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f0ab8390-79e5-4b06-8ea9-2ed464bbb451','d34f6abe-03be-45c1-8362-b1ca2783d282','SAFFANA ADZKIYA CAHYANI','saffana adzkiya cahyani','KELAS 3B',1791867587966);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9a971f8c-bee9-4bf3-9bd6-6a0b379d1671','d34f6abe-03be-45c1-8362-b1ca2783d282','ZEA NAZAHA ALMAHYRA','zea nazaha almahyra','KELAS 3A',1791867587967);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a32938e3-284e-4360-bd11-d7ab63ea6102','d34f6abe-03be-45c1-8362-b1ca2783d282','YUAN CALISTA AL ANFAL','yuan calista al anfal','KELAS 3A',1791867587967);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('650c9bb8-5140-4cf1-940b-41892e4d1006','d34f6abe-03be-45c1-8362-b1ca2783d282','SHEZA FIONA ZHAFIRAH','sheza fiona zhafirah','KELAS 3A',1791867588057);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0b54867b-cc96-430e-a28a-2daf137ee1cf','d34f6abe-03be-45c1-8362-b1ca2783d282','IBRAHIM ELHAQ','ibrahim elhaq','KELAS 2A',1791867588058);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9bd74e0b-e3ca-4475-b52c-489f74cf2c50','d34f6abe-03be-45c1-8362-b1ca2783d282','NAHLA NAZHAFARIN CHOIRUNNISA','nahla nazhafarin choirunnisa','KELAS 3B',1791867588058);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e13fdec2-a34d-4187-918e-c38587ec3c07','d34f6abe-03be-45c1-8362-b1ca2783d282','FAYRA HAFIZHA DRAJAT','fayra hafizha drajat','KELAS 3B',1791867588059);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4778a007-6067-4a52-b3cb-9c9ada12db53','d34f6abe-03be-45c1-8362-b1ca2783d282','Faizh Athaya Al Ghifari','faizh athaya al ghifari','KELAS 3A',1791867588059);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('06841ab6-06cc-4ac4-be64-4bacbb69ed3c','d34f6abe-03be-45c1-8362-b1ca2783d282','GAVIN ARDIANSYAH','gavin ardiansyah','KELAS 2B',1791867588060);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7485c829-d0f7-45b3-afee-2632182ee7a8','d34f6abe-03be-45c1-8362-b1ca2783d282','DESTIAN AZKA ALFATIH','destian azka alfatih','KELAS 3B',1791867588060);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('d5d08051-9e06-4257-984d-4d343df964fb','d34f6abe-03be-45c1-8362-b1ca2783d282','ADAM FAIZ AL ARKHAN','adam faiz al arkhan','KELAS 3A',1791867588060);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a4541815-54d3-40be-999a-95c858e13b58','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD DZIKRI AL GHIFARI','muhammad dzikri al ghifari','KELAS 3A',1791867588145);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('cb7dbf42-fc5e-4c29-820b-c32b0da0ce66','d34f6abe-03be-45c1-8362-b1ca2783d282','Ghaisan Nadil Abqori','ghaisan nadil abqori','KELAS 3A',1791867588145);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('903c9867-762f-4d80-9313-118f700a7b43','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD ARKAN ALFARIZ','muhammad arkan alfariz','KELAS 3B',1791867588156);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('95df6575-7784-49d5-b251-e904c8a5c7bf','d34f6abe-03be-45c1-8362-b1ca2783d282','QILBI LUTHFIAH AR RAHMAH','qilbi luthfiah ar rahmah','KELAS 3A',1791867588157);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e661ef6a-9936-485c-9d7b-9e7c23a1ce59','d34f6abe-03be-45c1-8362-b1ca2783d282','ARISHA NADHIFA','arisha nadhifa','KELAS 3B',1791867588158);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('079b0110-3caa-448d-9e27-fd6f1cdb965a','d34f6abe-03be-45c1-8362-b1ca2783d282','HANS SYAFIQ','hans syafiq','KELAS 3B',1791867588158);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6fe05f5b-f3ec-4acb-8dd3-1aeceed880f2','d34f6abe-03be-45c1-8362-b1ca2783d282','FAWWAZ MUSSYAFA BARKAH','fawwaz mussyafa barkah','KELAS 3B',1791867588158);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('eb148e5c-0e24-40a0-9a4c-510d41ec3e6c','d34f6abe-03be-45c1-8362-b1ca2783d282','NISSA FATHUR RISQIYA','nissa fathur risqiya','KELAS 3A',1791867588159);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9760e7f7-4b01-45bb-b481-da2b472a9bf4','d34f6abe-03be-45c1-8362-b1ca2783d282','YAZID ABIDZAR ALGHIFARI','yazid abidzar alghifari','KELAS 3B',1791867588159);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('538aadca-d9ba-42eb-baa8-96298605371c','d34f6abe-03be-45c1-8362-b1ca2783d282','ABDURRAHMAN AL JUNDI','abdurrahman al jundi','KELAS 3B',1791867588160);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ab957fca-4f01-4877-b726-3486e92ea8f0','d34f6abe-03be-45c1-8362-b1ca2783d282','QIANA NAFEZA AZKIYA','qiana nafeza azkiya','KELAS 3A',1791867588160);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f242f540-7464-4778-8d9b-bf8e88022f8a','d34f6abe-03be-45c1-8362-b1ca2783d282','UDHMA KHOLIFATUN NISA','udhma kholifatun nisa','KELAS 3B',1791867588161);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ebbff293-fcc7-49c9-ac11-9a6a5934794d','d34f6abe-03be-45c1-8362-b1ca2783d282','YAHYA NIZAR KHOIRULLAH','yahya nizar khoirullah','KELAS 3A',1791867588161);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ab4992d7-e5da-4918-b606-a11331e1fa3e','d34f6abe-03be-45c1-8362-b1ca2783d282','HANAF NUR AZIZAH','hanaf nur azizah','KELAS 3B',1791867588161);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3004b232-ffe0-45e3-a19a-9e9e506a4987','d34f6abe-03be-45c1-8362-b1ca2783d282','BINTANG IKHSAN IHROM','bintang ikhsan ihrom','KELAS 3A',1791867588162);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('073ec3ca-2335-46ea-9073-deb1babda537','d34f6abe-03be-45c1-8362-b1ca2783d282','FAIZAH AL HAURA','faizah al haura','KELAS 3A',1791867588162);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('77044d59-3af6-4a76-89e0-b8c2d15dc7b7','d34f6abe-03be-45c1-8362-b1ca2783d282','ALESHA FIONA AZZAHRA','alesha fiona azzahra','KELAS 3A',1791867588163);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f661bf0b-5e44-4d47-8111-7dcd58861a21','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMAD ARZHAN MAULANA','muhamad arzhan maulana','KELAS 3A',1791867588163);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b917280c-9fd3-4a56-bd8f-757ade58a723','d34f6abe-03be-45c1-8362-b1ca2783d282','ALKAFIA MAHEERA ULFA','alkafia maheera ulfa','KELAS 3B',1791867588163);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('17612b61-1ede-4d32-85d8-5f81d6f9a893','d34f6abe-03be-45c1-8362-b1ca2783d282','RAFFASYA HANIF ALVINO','raffasya hanif alvino','KELAS 3B',1791867588164);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b101d4bb-9aa8-4fc9-b532-0cbc49bdfc8a','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD GIBRAN FAHREZI GUNAWAN','muhammad gibran fahrezi gunawan','KELAS 3B',1791867588164);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('d78a4627-4b91-4ecd-9f1a-8373a46f89a2','d34f6abe-03be-45c1-8362-b1ca2783d282','FATIYA LUTHFI AQILA','fatiya luthfi aqila','KELAS 3B',1791867588165);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c2c052dc-c373-4a78-be0e-2f96cffeea35','d34f6abe-03be-45c1-8362-b1ca2783d282','ZAYN AL MALIK LEONARD NUGROHO','zayn al malik leonard nugroho','KELAS 3B',1791867588165);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('1d9ef449-c8e7-44d6-b35d-ed63d57cf6c4','d34f6abe-03be-45c1-8362-b1ca2783d282','DEFA YOGA PERMANA','defa yoga permana','KELAS 3B',1791867588166);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('08a46706-018c-4a18-9590-f1c6dfc3c73c','d34f6abe-03be-45c1-8362-b1ca2783d282','NADZIFA ALMAHYRA ZULKIFLI','nadzifa almahyra zulkifli','KELAS 3A',1791867588166);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('37277d84-5585-456a-8030-4fa92a96ad3a','d34f6abe-03be-45c1-8362-b1ca2783d282','M. Achazia Cetta','m. achazia cetta','KELAS 3B',1791867588166);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ab162ce1-93eb-4c80-9918-9899c857414f','d34f6abe-03be-45c1-8362-b1ca2783d282','Nadzira Almahyra Zulkifli','nadzira almahyra zulkifli','KELAS 3B',1791867588167);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('46fac1d1-3069-4b2c-81a7-adf997fdd6ed','d34f6abe-03be-45c1-8362-b1ca2783d282','MARYAM NUR HAMIDAH','maryam nur hamidah','KELAS 4B',1791867588167);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ace261a3-b17a-41d1-9aa6-a13eb3787ed4','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD FATHAN AL VINZA','muhammad fathan al vinza','KELAS 3A',1791867588292);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ecc012e8-a8d3-4eae-92f8-694fd5c5443b','d34f6abe-03be-45c1-8362-b1ca2783d282','HANIFA DZIYA RAMADHANI','hanifa dziya ramadhani','KELAS 3B',1791867588295);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f9199095-95af-4759-ad28-de93a93a771d','d34f6abe-03be-45c1-8362-b1ca2783d282','Elsa Intan Chantika Baguswara','elsa intan chantika baguswara','KELAS 4B',1791867588295);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('059482c9-d74c-4c03-a789-f43760b2d102','d34f6abe-03be-45c1-8362-b1ca2783d282','AIESHA PUTRI SINTA','aiesha putri sinta','KELAS 4B',1791867589728);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8a34dbed-0a19-43a1-aef1-327d5987741a','d34f6abe-03be-45c1-8362-b1ca2783d282','SHANUM KHAIRUNNISA','shanum khairunnisa','KELAS 4B',1791867589728);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b07484f4-9518-4361-a264-e12489686efd','d34f6abe-03be-45c1-8362-b1ca2783d282','DHAFIN HILAL RAFASYA','dhafin hilal rafasya','KELAS 4A',1791867589729);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('351e2c80-f02e-4f18-8592-0a917e3d999f','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD ATHA AL AZZAM','muhammad atha al azzam','KELAS 4A',1791867589729);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8c360092-f5c4-4a67-a6b6-2462e8c4eece','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD WILDAN ARKAN SAPUTRA','muhammad wildan arkan saputra','KELAS 4A',1791867589740);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4e416039-a36b-41f8-b15c-4c49053ba242','d34f6abe-03be-45c1-8362-b1ca2783d282','KAYSHA ZHAFIRA','kaysha zhafira','KELAS 4B',1791867589740);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0f542d40-09dd-41c8-a9c9-babc43f05427','d34f6abe-03be-45c1-8362-b1ca2783d282','AZALEA KHALIQA ZAHIRA','azalea khaliqa zahira','KELAS 4B',1791867589741);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('07dd3280-442f-4788-8ad9-0fbdbed27ff2','d34f6abe-03be-45c1-8362-b1ca2783d282','ARSHAKA WIBOWO','arshaka wibowo','KELAS 4A',1791867589741);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ad2c43cb-5592-4631-b151-3e1e4a310255','d34f6abe-03be-45c1-8362-b1ca2783d282','ZULFA MILA HUMAIROH','zulfa mila humairoh','KELAS 4B',1791867589742);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('025ab08b-b5a8-42e0-94ec-e55b16fd15c6','d34f6abe-03be-45c1-8362-b1ca2783d282','REGA KENZIE PRANAJA','rega kenzie pranaja','KELAS 4A',1791867589742);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('25547510-0c4a-46a9-8bbb-3dd6c5da94b8','d34f6abe-03be-45c1-8362-b1ca2783d282','ASMA AZ ZAHIDAH','asma az zahidah','KELAS 4B',1791867589742);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6b23ef6b-74f3-4352-a7d1-96e7470b1547','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD GIBRAL SYAHBANA','muhammad gibral syahbana','KELAS 3A',1791867589743);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('bd107d92-d7fc-4c0d-ae90-be37c45ed85e','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD IBRA SALMAN ZEN','muhammad ibra salman zen','KELAS 3B',1791867589743);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e0fa9825-9ac8-4166-b9d5-be11ba0c87d9','d34f6abe-03be-45c1-8362-b1ca2783d282','ASHILA AULIA PUTRI','ashila aulia putri','KELAS 3A',1791867589744);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('fb665b8d-218e-420f-9b34-1df299a7bece','d34f6abe-03be-45c1-8362-b1ca2783d282','FAIZ NUR RAMADHAN','faiz nur ramadhan','KELAS 4A',1791867589744);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('edb00d72-0d72-4cbf-aec5-99c316b86b71','d34f6abe-03be-45c1-8362-b1ca2783d282','ARSYIFA ZAURA SALSABILA','arsyifa zaura salsabila','KELAS 6B',1791867590432);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9bea67b3-c397-4f15-926b-5f13f2576bba','d34f6abe-03be-45c1-8362-b1ca2783d282','ROSI CALISTA ANASTASYA','rosi calista anastasya','KELAS 5B',1791867590432);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e55671d4-7f06-4088-a6cf-8e41e02953d0','d34f6abe-03be-45c1-8362-b1ca2783d282','Vinno Dwi Sebastian','vinno dwi sebastian','KELAS 5A',1791867590433);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e0bd32a5-1c25-4672-be06-a1fdda89293b','d34f6abe-03be-45c1-8362-b1ca2783d282','FAKHRIE ZHAFRAN KHAIRY','fakhrie zhafran khairy','KELAS 6A',1791867590433);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ff70f9fb-c6dc-4040-85f2-70fc14ce744e','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD AZMY MUBAROK','muhammad azmy mubarok','KELAS 5A',1791867590434);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4555c99f-a230-4588-9fce-95bed55d5f13','d34f6abe-03be-45c1-8362-b1ca2783d282','RIFKY PUTRA PRASETIO','rifky putra prasetio','KELAS 5A',1791867590434);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('98d8471b-3527-4b06-86b4-f5181cbb3ae9','d34f6abe-03be-45c1-8362-b1ca2783d282','ZHAFIR AUSYAF ELTSAQIF DANDI','zhafir ausyaf eltsaqif dandi','KELAS 6A',1791867590434);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e0e226e3-6e05-430b-afff-0ca37b68794f','d34f6abe-03be-45c1-8362-b1ca2783d282','MIFTAHUL ROSITA PUTRI','miftahul rosita putri','KELAS 6B',1791867590435);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7fd24a3e-e49a-44e4-9ecc-e0f2c094e035','d34f6abe-03be-45c1-8362-b1ca2783d282','ZAHIRA KAMILA','zahira kamila','KELAS 5B',1791867590435);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b6733f3b-e243-49a3-98f2-1ed88f3ab227','d34f6abe-03be-45c1-8362-b1ca2783d282','SHAKIRA FAIRUZ AZ ZAHRA','shakira fairuz az zahra','KELAS 5B',1791867590436);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('20ae89d8-7e63-4244-baa3-1ca98890dd6a','d34f6abe-03be-45c1-8362-b1ca2783d282','NAJWA SUNNY AULIA','najwa sunny aulia','KELAS 5B',1791867590436);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('918daac1-f368-4861-8a21-af9fa0f91518','d34f6abe-03be-45c1-8362-b1ca2783d282','SYAKILLA FITRIANY','syakilla fitriany','KELAS 5B',1791867590436);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('73fc9dd9-0652-430c-9b9f-9d0049230bf8','d34f6abe-03be-45c1-8362-b1ca2783d282','AL FATTIN RIGA AZIZAH','al fattin riga azizah','KELAS 5B',1791867590437);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('19f887b3-53f7-464f-8820-9c2bd6eb8974','d34f6abe-03be-45c1-8362-b1ca2783d282','GHOZI WILDAN AL FATIH','ghozi wildan al fatih','KELAS 5A',1791867590437);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('2cf9a0b9-1518-434e-8a93-8fed0adff39c','d34f6abe-03be-45c1-8362-b1ca2783d282','QURROTA AINI','qurrota aini','KELAS 4B',1791867590438);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('1b39b17a-4b5f-4051-8c0f-87f41b9015a6','d34f6abe-03be-45c1-8362-b1ca2783d282','AINIYA FAUZIA AZMI','ainiya fauzia azmi','KELAS 4B',1791867591045);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('751815c3-d4a0-4ee2-8406-97b824f7fea9','d34f6abe-03be-45c1-8362-b1ca2783d282','GIOVANO RAMADHANI','giovano ramadhani','KELAS 4A',1791867591046);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f98b471b-1895-425b-9c04-0bbfa49bc340','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD TA''QI ADNAN','muhammad ta''qi adnan','KELAS 4A',1791867591046);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('054c26ca-5e7c-4285-898c-6e6dc57b8e98','d34f6abe-03be-45c1-8362-b1ca2783d282','NAURA CATUR CAHYA NINGRUM','naura catur cahya ningrum','KELAS 5B',1791867591047);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('879bd68e-36ad-4907-b0d2-8bf1c63ae51c','d34f6abe-03be-45c1-8362-b1ca2783d282','DZALDAN NAUFAL HABIBI','dzaldan naufal habibi','KELAS 5A',1791867591047);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('baa7bdd8-4b9c-4b96-9c49-9d0e7a4f00fb','d34f6abe-03be-45c1-8362-b1ca2783d282','ADITYA RAFFA SAPUTRA','aditya raffa saputra','KELAS 5A',1791867591048);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('5f3842ad-e763-4764-be98-306751dc577f','d34f6abe-03be-45c1-8362-b1ca2783d282','AIDIL DAYU ANGGRAINI','aidil dayu anggraini','KELAS 5B',1791867591048);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a457b842-25cd-46e0-a300-ad52db320ad5','d34f6abe-03be-45c1-8362-b1ca2783d282','ZAKILA HUDA','zakila huda','KELAS 5A',1791867591049);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4df217a6-b4cd-4078-b963-bfb379bb781a','d34f6abe-03be-45c1-8362-b1ca2783d282','KAYLA ATHAYA APRIYANTO','kayla athaya apriyanto','KELAS 5B',1791867591049);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e10bc16c-8647-41ad-8c74-6f5387aa2512','d34f6abe-03be-45c1-8362-b1ca2783d282','JASMINE SAAFIA HASNA','jasmine saafia hasna','KELAS 5B',1791867591049);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('cac4a1ef-bb30-4056-ae4b-a55eabb799bd','d34f6abe-03be-45c1-8362-b1ca2783d282','ZEKO PRATAMA WIBOWO','zeko pratama wibowo','KELAS 5A',1791867591050);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('bdbfd5fe-847b-4fad-8750-036966b69e1c','d34f6abe-03be-45c1-8362-b1ca2783d282','ADIBA SHAKILA ARSYFA','adiba shakila arsyfa','KELAS 4B',1791867591050);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c3fee044-b363-4ce2-8d3b-fb3bfa2446d7','d34f6abe-03be-45c1-8362-b1ca2783d282','ALYA SILMI AFIQAH','alya silmi afiqah','KELAS 5B',1791867591051);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('5a24bfae-6b02-4798-9781-4eeb88041914','d34f6abe-03be-45c1-8362-b1ca2783d282','MOZA TALITA AGRISTINA','moza talita agristina','KELAS 5B',1791867591051);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('d4a204b2-6094-40c2-9978-e5eeb9ee13bf','d34f6abe-03be-45c1-8362-b1ca2783d282','RAFANDA AYUNDIA MUKHBITA','rafanda ayundia mukhbita','KELAS 5B',1791867591068);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('5efde222-506e-427e-940a-af80371c8234','d34f6abe-03be-45c1-8362-b1ca2783d282','NAURA SALSABIIL HUSNA','naura salsabiil husna','KELAS 5B',1791867591068);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('709eeff9-1cbe-404a-989d-17c4ea14b272','d34f6abe-03be-45c1-8362-b1ca2783d282','HANAN HISYAMUFID SAPUTRA','hanan hisyamufid saputra','KELAS 5A',1791867591791);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9f803e3d-5fb0-4a00-952c-562ee2b3c586','d34f6abe-03be-45c1-8362-b1ca2783d282','RAFA ALVARO FAUZI','rafa alvaro fauzi','KELAS 5A',1791867591791);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a1c8c98d-3975-403e-908d-4c5cf9bace44','d34f6abe-03be-45c1-8362-b1ca2783d282','ADEEVA AFSHEEN MYSHA','adeeva afsheen mysha','KELAS 5B',1791867591792);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6eddc581-03c2-4683-a48b-d9c02d8c8280','d34f6abe-03be-45c1-8362-b1ca2783d282','KAISAN RIZQI ANNAFI','kaisan rizqi annafi','KELAS 5A',1791867591792);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8d41d197-8856-4415-8ec3-9b753af85034','d34f6abe-03be-45c1-8362-b1ca2783d282','ALDA SAUFA ASHKARIDA','alda saufa ashkarida','KELAS 5B',1791867591792);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('5c814cfe-66ad-414b-b2ed-e58f1615b6ec','d34f6abe-03be-45c1-8362-b1ca2783d282','RICO SYARIF HANNURAFIQ','rico syarif hannurafiq','KELAS 5A',1791867591793);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3e260531-b24a-4774-a1a8-caf1c6cace6f','d34f6abe-03be-45c1-8362-b1ca2783d282','MUKHAMMAD RADIAN ASSYAMSI','mukhammad radian assyamsi','KELAS 5A',1791867591793);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('d9362a79-7809-4740-9ec5-9338964e79dc','d34f6abe-03be-45c1-8362-b1ca2783d282','NARENDRA AKSA DZULHILMI','narendra aksa dzulhilmi','KELAS 5A',1791867591794);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('90bb46e1-6c15-4dc5-bcb6-c03681670bdb','d34f6abe-03be-45c1-8362-b1ca2783d282','ADIBA SHAKILA ATMARINI','adiba shakila atmarini','KELAS 5B',1791867591794);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('91d93b1d-889d-4153-84d3-cc44491d0250','d34f6abe-03be-45c1-8362-b1ca2783d282','ABDUL AZIZ FATHUDIN','abdul aziz fathudin','KELAS 4A',1791867591794);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('44a538fa-67b2-41b8-a90c-545bcc45f560','d34f6abe-03be-45c1-8362-b1ca2783d282','AZZAHRA RIZQI RAMADHANI','azzahra rizqi ramadhani','KELAS 5B',1791867591795);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('253ce512-e4d3-4b6e-afd8-fd230c61ec90','d34f6abe-03be-45c1-8362-b1ca2783d282','ANINDYA ZULAIKHA ARIFIN','anindya zulaikha arifin','KELAS 5B',1791867591795);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ba4e2dbc-6d4a-41c0-ad8d-47c23c4297fa','d34f6abe-03be-45c1-8362-b1ca2783d282','RIFA RAHMAH AZZAHRA','rifa rahmah azzahra','KELAS 5B',1791867591795);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e540c0ec-b6c8-4831-b9bd-284c0ee83d18','d34f6abe-03be-45c1-8362-b1ca2783d282','BADRINA ANINDYA ARDHANI','badrina anindya ardhani','KELAS 5B',1791867591796);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3baf8e47-2a3e-4112-939d-c18885e3a6be','d34f6abe-03be-45c1-8362-b1ca2783d282','ABDULLAH KHOIRUL AZZAM','abdullah khoirul azzam','KELAS 4A',1791867591796);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ed624eeb-3055-4255-b273-c54a8cab0279','d34f6abe-03be-45c1-8362-b1ca2783d282','AFFAN GHIYATSA AL FALAH','affan ghiyatsa al falah','KELAS 5A',1791867591797);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('139768bd-7efa-45ac-8426-69b8b8836306','d34f6abe-03be-45c1-8362-b1ca2783d282','FAZWA ZARIFA AL KAUSAR','fazwa zarifa al kausar','KELAS 6B',1791867592631);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('69086434-edbd-4af8-8819-94bb1da73f13','d34f6abe-03be-45c1-8362-b1ca2783d282','SHAZIA SALIMATUDINA HUMAIRA','shazia salimatudina humaira','KELAS 6B',1791867592631);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4b770124-8aa5-4862-9c47-e805c59cdc49','d34f6abe-03be-45c1-8362-b1ca2783d282','TAQIYA KHOIRINA ASYIQIN','taqiya khoirina asyiqin','KELAS 6B',1791867592632);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8401bd6a-64d7-481a-9287-0eb742accb17','d34f6abe-03be-45c1-8362-b1ca2783d282','LINTANG EUNA SALSABILA','lintang euna salsabila','KELAS 6B',1791867592632);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('2745492e-ea0b-4ab7-b0d9-490fd7b5a8eb','d34f6abe-03be-45c1-8362-b1ca2783d282','HAFIDZ WAHYU RILO PAMBUDI','hafidz wahyu rilo pambudi','KELAS 6A',1791867592633);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c3a9850c-2bf8-4729-be58-22cf7eff3bb9','d34f6abe-03be-45c1-8362-b1ca2783d282','HANIFAH RAFIFAH SHALIHAH','hanifah rafifah shalihah','KELAS 6B',1791867592633);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b7052fec-5f4d-4039-b8ef-fd6acb118b4f','d34f6abe-03be-45c1-8362-b1ca2783d282','JUNDI FADHIL AMRULLAH','jundi fadhil amrullah','KELAS 6A',1791867592634);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('efbea2a5-1a98-4df5-860b-0be1c1d73a00','d34f6abe-03be-45c1-8362-b1ca2783d282','ALGIS GANENDRA HUMAYUN','algis ganendra humayun','KELAS 6A',1791867592634);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('2b920a4b-66a0-4cd2-8ad1-3ca3655970c4','d34f6abe-03be-45c1-8362-b1ca2783d282','FAHRIL NAWAS AL BIRUNIY','fahril nawas al biruniy','KELAS 6A',1791867592635);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('fda99846-5a67-43c2-8188-7681215468b0','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD AL KHALID','muhammad al khalid','KELAS 6A',1791867592635);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('85d7f5a7-feb8-40ba-841d-421fc4bf3a87','d34f6abe-03be-45c1-8362-b1ca2783d282','ANNISA ZHARIFAH IZZATUL JANNAH','annisa zharifah izzatul jannah','KELAS 6B',1791867592635);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('316a1e0e-1480-4130-839f-d5ddb8fb6ed5','d34f6abe-03be-45c1-8362-b1ca2783d282','SULTAN TAQIYAN','sultan taqiyan','KELAS 1A',1791867592637);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0b9576ed-2d8e-476c-8052-6f52f25729d5','d34f6abe-03be-45c1-8362-b1ca2783d282','ERINKA ZEA ASFA','erinka zea asfa','KELAS 1A',1791867592638);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('29ccc2af-2acc-4a08-ae5d-36c67cff4d81','d34f6abe-03be-45c1-8362-b1ca2783d282','ALBIE KALANDRA','albie kalandra','KELAS 1A',1791867592771);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8128e2ef-4cd5-49ae-9d85-9996c2303eed','d34f6abe-03be-45c1-8362-b1ca2783d282','FARIS RAFFASYA HAFIZ','faris raffasya hafiz','KELAS 1A',1791867592771);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7668aa0e-4f4a-44ff-a240-6dd47b926358','d34f6abe-03be-45c1-8362-b1ca2783d282','MARYAMA NURIZAYYANA SIGIT','maryama nurizayyana sigit','KELAS 1A',1791867592771);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e0a90cf9-341c-439c-a3e3-7a23a5d84347','d34f6abe-03be-45c1-8362-b1ca2783d282','AHMAD SAIFUDIN ALFARISQY','ahmad saifudin alfarisqy','KELAS 1A',1791867592773);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6b295267-fd12-40cc-ae99-9f3f42e8f2d7','d34f6abe-03be-45c1-8362-b1ca2783d282','SEKAR KIRANA ZULAIKHA','sekar kirana zulaikha','KELAS 2B',1791867592774);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('22a57427-d8b8-4c09-9c3c-1fd95577b425','d34f6abe-03be-45c1-8362-b1ca2783d282','NABILA ALFATHUNNISA','nabila alfathunnisa','KELAS 2A',1791867592774);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('60b5f04b-d71e-4297-8fda-a2cd6eb25846','d34f6abe-03be-45c1-8362-b1ca2783d282','AISYAH KHANSA MUTHIA','aisyah khansa muthia','KELAS 1A',1791867592774);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('29175428-7138-4a87-a49d-9c57620881b2','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD ALFAATIH ARIFIN','muhammad alfaatih arifin','KELAS 1A',1791867592775);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7e9aba04-868b-427d-b6c5-cc8f4d0b31a3','d34f6abe-03be-45c1-8362-b1ca2783d282','VANIA ANTIKA SARI','vania antika sari','KELAS 1A',1791867592775);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('16fd0540-edf7-496c-ba7e-9101202279bd','d34f6abe-03be-45c1-8362-b1ca2783d282','MU''ADZ SAAJID DHUHA','mu''adz saajid dhuha','KELAS 2B',1791867592775);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e6730d0d-7247-4de5-97c2-b62f10863bb5','d34f6abe-03be-45c1-8362-b1ca2783d282','ABID AQILA PRANAJA MUSTOFA','abid aqila pranaja mustofa','KELAS 6A',1791867592882);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9cb7c2c0-414a-4e8f-83d8-38bb41aac06b','d34f6abe-03be-45c1-8362-b1ca2783d282','AHMAD WAFIQUL HAFIZH AL AZMI','ahmad wafiqul hafizh al azmi','KELAS 6A',1791867592882);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3f2b4c28-d094-452a-bea0-f56aae6f3f74','d34f6abe-03be-45c1-8362-b1ca2783d282','NAURA AL AFSHEENA SALAMMUDIN','naura al afsheena salammudin','KELAS 6B',1791867592883);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0f671c7f-b3df-45a6-9667-9472c6b3e28a','d34f6abe-03be-45c1-8362-b1ca2783d282','AL FATTAH RIGA RAMADHAN','al fattah riga ramadhan','KELAS 6A',1791867592883);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('4b42cd5c-dfae-4902-9e7d-5cca7bd7a422','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD BILAL KHAFADI BARKAH','muhammad bilal khafadi barkah','KELAS 6A',1791867592884);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('1538bab8-6c53-42e2-886f-07bb10786894','d34f6abe-03be-45c1-8362-b1ca2783d282','ANZA DANIS ABIYU ANWAR','anza danis abiyu anwar','KELAS 6A',1791867592884);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f9b2a86c-2749-4151-90c1-d3c33b05de48','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD YUSUF HABIBI','muhammad yusuf habibi','KELAS 5A',1791867593958);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('31d49cf1-4957-4701-a2eb-89fd6eaec69f','d34f6abe-03be-45c1-8362-b1ca2783d282','FADHLIKA AZHIM AL-FARUQ','fadhlika azhim al-faruq','KELAS 6A',1791867593959);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('7f2b709f-b940-445b-b46b-517403880037','d34f6abe-03be-45c1-8362-b1ca2783d282','M DESTA TRI EDI JATMIKO','m desta tri edi jatmiko','KELAS 6A',1791867593959);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('333c1a26-e070-4988-868a-20e3c6e03a80','d34f6abe-03be-45c1-8362-b1ca2783d282','HILMI NIVAN AL GHOZALI','hilmi nivan al ghozali','KELAS 6A',1791867593960);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8008f9a5-89af-4043-b7da-54d87da44e82','d34f6abe-03be-45c1-8362-b1ca2783d282','HIBATULLAH AFHAM BARRUN','hibatullah afham barrun','KELAS 6A',1791867593960);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8ce276d7-3731-42bb-beda-b8e24a9efd42','d34f6abe-03be-45c1-8362-b1ca2783d282','ABDURRAHMAN RASYID SHIDDIQ','abdurrahman rasyid shiddiq','KELAS 6A',1791867593961);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('96cdd652-6b78-4375-aa5d-b08ad4913e98','d34f6abe-03be-45c1-8362-b1ca2783d282','PRADITIA HADYAN RIZANDI','praditia hadyan rizandi','KELAS 6A',1791867593961);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('48086931-8ee8-414f-a4c9-89cb05708bc4','d34f6abe-03be-45c1-8362-b1ca2783d282','ALIANSYAH YUDI SAHPUTRA','aliansyah yudi sahputra','KELAS 6A',1791867593962);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('485d9e20-2270-4057-9548-5e2f3c61f398','d34f6abe-03be-45c1-8362-b1ca2783d282','AGHA AFKAR PRAYUDA','agha afkar prayuda','KELAS 6A',1791867593962);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('778d08c5-103e-40f8-a812-4f9d412e5971','d34f6abe-03be-45c1-8362-b1ca2783d282','NAURA AZZANI WIJAYA','naura azzani wijaya','KELAS 6B',1791867593962);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('bfba8008-bcae-4a8e-98f3-ca3b4b0bb349','d34f6abe-03be-45c1-8362-b1ca2783d282','FADJRI HABIB WAHYUDI','fadjri habib wahyudi','KELAS 6A',1791867593963);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('926dea4e-9725-4b75-9ad5-ce6429f70497','d34f6abe-03be-45c1-8362-b1ca2783d282','QUEENZI SAKILA','queenzi sakila','KELAS 6B',1791867593963);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a2f1de7b-db25-47a9-b867-8adf0eca889a','d34f6abe-03be-45c1-8362-b1ca2783d282','NADHIF HANAN KURNIAWAN','nadhif hanan kurniawan','KELAS 6A',1791867593971);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f572131e-d77c-4b22-993d-1646cd8a1abf','d34f6abe-03be-45c1-8362-b1ca2783d282','UFAIRA ADZRA ARDI','ufaira adzra ardi','KELAS 6B',1791867593971);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('753a94ea-c075-451e-acee-09f4c6dec5c0','d34f6abe-03be-45c1-8362-b1ca2783d282','NESSIA SIDQIA AL-ULA','nessia sidqia al-ula','KELAS 6B',1791867593972);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('547b5f73-1474-41b1-9b3d-3e676a7088af','d34f6abe-03be-45c1-8362-b1ca2783d282','FATHAN ABDULLOH','fathan abdulloh','KELAS 6A',1791867593972);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ecf1d836-bf06-48c3-b427-6038b2aeb888','d34f6abe-03be-45c1-8362-b1ca2783d282','AYUDIA INARA','ayudia inara','KELAS 6B',1791867594395);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('419a74b4-5a9e-4cf3-9016-3073748ca031','d34f6abe-03be-45c1-8362-b1ca2783d282','AFIF FAUZAN ALDIN','afif fauzan aldin','KELAS 6A',1791867594395);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('2592b622-0eea-43e7-9972-f35e8fb71457','d34f6abe-03be-45c1-8362-b1ca2783d282','AZZAM FAKHRIE AL RIZKY','azzam fakhrie al rizky','KELAS 6A',1791867594396);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b0e95c39-fa95-4d93-894e-56d28068a2f5','d34f6abe-03be-45c1-8362-b1ca2783d282','LAILA ABIDA ADNAN','laila abida adnan','KELAS 6B',1791867594397);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('079fe0fb-43b0-4001-8bbd-3e64fc6cea4c','d34f6abe-03be-45c1-8362-b1ca2783d282','AHMAD AZAM FATHURRAHMAN','ahmad azam fathurrahman','KELAS 5A',1791867629553);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('09c2a5e5-269c-4eb7-936a-989e08ce6ab5','d34f6abe-03be-45c1-8362-b1ca2783d282','DZAKIYYAH ALYA AL HUSNA','dzakiyyah alya al husna','KELAS 4B',1791867629694);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0dbac8f4-627f-4295-84f2-327d6f37438e','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD SA''AD AL FAQIH','muhammad sa''ad al faqih','KELAS 4A',1791867629821);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('12bd8f26-fc58-4a28-9857-dc666fbf0e0f','d34f6abe-03be-45c1-8362-b1ca2783d282','RIZQULLAH ALZAM DZAKY','rizqullah alzam dzaky','KELAS 5A',1791867629958);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('209111d4-6a54-4ba6-8a22-b2390af44bfc','d34f6abe-03be-45c1-8362-b1ca2783d282','KHANZA HAURA SASMITA','khanza haura sasmita','KELAS 4B',1791867630090);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('278603d6-e28a-415b-ad2c-a5c2d43096b9','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD HUSAIN ASYKARI','muhammad husain asykari','KELAS 4A',1791867630275);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('2815f999-99b7-460f-8f35-17cb7d68f9c0','d34f6abe-03be-45c1-8362-b1ca2783d282','ALMAHYRA RANATEALUM','almahyra ranatealum','KELAS 4B',1791867630390);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('363969e3-0f83-49e0-8b05-ea498f80d761','d34f6abe-03be-45c1-8362-b1ca2783d282','AZZALIQA ZEVANNA PUTRI MAHMUDHY','azzaliqa zevanna putri mahmudhy','KELAS 4B',1791867630526);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('394a1a72-9c9b-42a0-898f-82593ee9d7b4','d34f6abe-03be-45c1-8362-b1ca2783d282','ADZKIA ALESHA','adzkia alesha','KELAS 4B',1791867630640);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('3d002ddd-5d85-4c77-9124-2e10f6d3cf94','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD ADITYA NAUFAL MAULANA','muhammad aditya naufal maulana','KELAS 4A',1791867630779);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('49742a1a-fd30-4918-b76d-d3ff3d7d6ab1','d34f6abe-03be-45c1-8362-b1ca2783d282','ANDYRA NAIFA FADHEELA','andyra naifa fadheela','KELAS 4B',1791867630938);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('500425a2-2dd1-45c1-a900-b1d023be8e62','d34f6abe-03be-45c1-8362-b1ca2783d282','AISYAH HASNA ZAHIDAH','aisyah hasna zahidah','KELAS 4B',1791867631043);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6551ec3d-9668-47aa-9fc8-83a60afd3dab','d34f6abe-03be-45c1-8362-b1ca2783d282','HANNA SYAHIDAH','hanna syahidah','KELAS 4B',1791867631190);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('668d1df5-ed48-46dc-afbc-8f2cb72cd630','d34f6abe-03be-45c1-8362-b1ca2783d282','TIARA FARASYA','tiara farasya','KELAS 4B',1791867631331);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6ab9aeba-86b6-4d59-b923-337e7740deca','d34f6abe-03be-45c1-8362-b1ca2783d282','HILYA ALMIRA RAMADHANI','hilya almira ramadhani','KELAS 5B',1791867631459);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('6caa5f06-7830-46d1-a9e2-11c2c5fb89f6','d34f6abe-03be-45c1-8362-b1ca2783d282','ABRISAM REINAN','abrisam reinan','KELAS 6A',1791867631574);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('8ba2430b-12fe-4a2e-9ebb-6921061e34d6','d34f6abe-03be-45c1-8362-b1ca2783d282','KEISHA ANINDYA AZIZAH','keisha anindya azizah','KELAS 4B',1791867631716);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('985e794a-3d33-4d3f-9661-8c07363a1021','d34f6abe-03be-45c1-8362-b1ca2783d282','Fahmi Adzaki Al Ghifari','fahmi adzaki al ghifari','KELAS 4A',1791867631865);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9d763664-84d9-4109-a911-d6e3c003dcdc','d34f6abe-03be-45c1-8362-b1ca2783d282','KINAN ROMEESA FARZANA','kinan romeesa farzana','KELAS 4B',1791867632024);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ab4502de-1b90-43af-b16b-03f2c1380a24','d34f6abe-03be-45c1-8362-b1ca2783d282','TALITA IZATUNISA ATMOKO','talita izatunisa atmoko','KELAS 4B',1791867632156);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c8ca1a69-3b3b-485f-b023-790bb7ce6a0e','d34f6abe-03be-45c1-8362-b1ca2783d282','ALENA CARLISE','alena carlise','KELAS 6B',1791867632286);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('cd7ebe31-5f05-42c4-a5cc-e01ddd5cbb03','d34f6abe-03be-45c1-8362-b1ca2783d282','MUHAMMAD WAFI AKHDAN','muhammad wafi akhdan','KELAS 4A',1791867632411);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('eb6a33c8-142b-4af0-8f32-be0acb06e87b','d34f6abe-03be-45c1-8362-b1ca2783d282','LASHIRA ZAIBA SHANUM','lashira zaiba shanum','KELAS 4B',1791867632539);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ec1e4fd3-ce17-47ef-8d5e-4541d0c00b5b','d34f6abe-03be-45c1-8362-b1ca2783d282','SAUDAH AL HAFSHOH','saudah al hafshoh','KELAS 4B',1791867632675);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('ef700a44-72f8-49ae-8213-28662e6d7a9c','d34f6abe-03be-45c1-8362-b1ca2783d282','HADIF KHIAR AKHSAN','hadif khiar akhsan','KELAS 5A',1791867632784);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f0e5d271-7865-49de-8ed4-721f3ac6dc29','d34f6abe-03be-45c1-8362-b1ca2783d282','HUMAIRA HANUN ATHALLAIQA','humaira hanun athallaiqa','KELAS 4B',1791867632899);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('79d8380e-ded9-4fa7-9fba-aace9d50e8a1','d34f6abe-03be-45c1-8362-b1ca2783d282','Test','test','',1791885442994);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('fb3e2681-0d71-4b95-bd61-b829b9775d45','d34f6abe-03be-45c1-8362-b1ca2783d282','Cona','cona','',1791892655933);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f6f5befa-b56a-4eef-bbf2-6c6e89f42cdb','d34f6abe-03be-45c1-8362-b1ca2783d282','Okjsjs','okjsjs','',1791896805932);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('1521240d-8f48-45ab-b6b0-77928ad9ce2f','cf9df948-7d61-428b-a8f5-035e0f5820ab','Hasyim','hasyim','',1791897216610);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('64bda847-d1f3-4572-ab25-aad5549534de','cf9df948-7d61-428b-a8f5-035e0f5820ab','Foto','foto','',1791897252792);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a2c48994-2eca-4c8d-bd63-a779536343d5','d34f6abe-03be-45c1-8362-b1ca2783d282','Entry gate','entry gate','',1791942241524);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('5fb70f25-29c9-45ae-8d25-623236be14ca','d34f6abe-03be-45c1-8362-b1ca2783d282','Check','check','',1791948198497);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('a1b26b0c-54e1-42ba-8b3e-8dde72f34d33','d34f6abe-03be-45c1-8362-b1ca2783d282','Uji Coba','uji coba','',1791948480295);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('af6d8a03-1c8b-4b44-8027-635eb37cf17b','d34f6abe-03be-45c1-8362-b1ca2783d282','Ok cehck','ok cehck','',1792155233504);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('45fa9e86-e856-4e58-a0f0-4c505726fd35','d34f6abe-03be-45c1-8362-b1ca2783d282','Tesy','tesy','',1792156863435);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('51d8997a-9349-4809-a9cc-0ac378fc2512','d34f6abe-03be-45c1-8362-b1ca2783d282','Ok ccjdk','ok ccjdk','',1792157061612);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('e8b7b27c-6b4c-48f4-9145-7c80f08da5fa','d34f6abe-03be-45c1-8362-b1ca2783d282','Test video','test video','',1792164074191);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f2ed7c4a-d71f-4f60-848f-7ec68f8f3392','d34f6abe-03be-45c1-8362-b1ca2783d282','Tetst','tetst','',1792165943294);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('b8b46104-16a9-444f-967a-05807181db58','d34f6abe-03be-45c1-8362-b1ca2783d282','I uh h','i uh h','',1792166017634);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('79272567-7ba4-4d35-a86c-bc33fe770fbf','d34f6abe-03be-45c1-8362-b1ca2783d282','Ok siap','ok siap','',1792188893823);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('97c2083b-b812-4242-905d-453af8138945','d34f6abe-03be-45c1-8362-b1ca2783d282','Door','door','',1792189414890);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('0aef7932-4a5f-418d-8c26-774c9e256e2e','d34f6abe-03be-45c1-8362-b1ca2783d282','Hold On','hold on','',1792189455290);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('9f9138f2-0c89-4805-add7-eb59a63cb396','d34f6abe-03be-45c1-8362-b1ca2783d282','Table','table','',1792189747187);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f5ee6883-8274-44bf-8d9b-4911d4f3df10','d34f6abe-03be-45c1-8362-b1ca2783d282','Nice','nice','',1792194739251);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('c2c17544-fa71-4555-a377-52b074307ea0','d34f6abe-03be-45c1-8362-b1ca2783d282','Ok','ok','',1792194812337);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('777ad134-de81-4358-8bb5-4ffbbcd27e77','d34f6abe-03be-45c1-8362-b1ca2783d282','Okay','okay','',1792199238958);
INSERT INTO "children" ("id","account_id","name","name_key","class_name","created_at") VALUES('f29b6194-f6b1-4e16-9207-9eaf9de3180b','d34f6abe-03be-45c1-8362-b1ca2783d282','Pengajian Yayasan','pengajian yayasan','',1792289755317);
CREATE TABLE activities (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  UNIQUE (account_id, name_key)
);
CREATE TABLE photos (
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  id TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'photo' CHECK (kind IN ('photo','video')),
  filename TEXT NOT NULL,
  child_name TEXT NOT NULL,
  class_name TEXT NOT NULL DEFAULT '',
  activity_name TEXT NOT NULL DEFAULT '',
  captured_at INTEGER NOT NULL,
  saved_at INTEGER NOT NULL,
  mime TEXT NOT NULL,
  size_bytes INTEGER NOT NULL CHECK (size_bytes > 0),
  sha256 TEXT,
  device_id TEXT NOT NULL DEFAULT '',
  device_label TEXT NOT NULL DEFAULT '',
  r2_key TEXT NOT NULL UNIQUE,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  version INTEGER NOT NULL DEFAULT 1, note TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (account_id, id)
);
INSERT INTO "photos" ("account_id","id","kind","filename","child_name","class_name","activity_name","captured_at","saved_at","mime","size_bytes","sha256","device_id","device_label","r2_key","created_at","updated_at","version","note") VALUES('d34f6abe-03be-45c1-8362-b1ca2783d282','a9a19724-0be6-4d9d-871f-2f20fd95904b','photo','20261018_081205_Ok_001.jpg','Ok','','',1792285925958,1792285930518,'image/jpeg',1591200,'17403dee20450842eabb70f6838e3ca9434e7793656eed7a48530fb97a93caef','98007085-2668-4d40-82b8-4814062fa813','','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/a9a19724-0be6-4d9d-871f-2f20fd95904b',1792285933884,1792285933884,1,'');
INSERT INTO "photos" ("account_id","id","kind","filename","child_name","class_name","activity_name","captured_at","saved_at","mime","size_bytes","sha256","device_id","device_label","r2_key","created_at","updated_at","version","note") VALUES('d34f6abe-03be-45c1-8362-b1ca2783d282','edc50bbd-206b-4ad8-8b5c-5ded71c6bb9c','photo','20261018_091538_Pengajian_Yayasan_001.jpg','Pengajian Yayasan','','Pengajian Yayasan 101826 (Masjid Taqwa Salamsari)',1792289738934,1792289755082,'image/jpeg',801325,'6d42205ef9ae506249156081ed91eeec1a6f2bc4ab0f9a5b39d119cc0ca79593','98007085-2668-4d40-82b8-4814062fa813','','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/edc50bbd-206b-4ad8-8b5c-5ded71c6bb9c',1792289769024,1792289827529,3,'');
CREATE TABLE upload_reservations (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  photo_id TEXT NOT NULL,
  r2_key TEXT NOT NULL,
  reserved_size INTEGER NOT NULL CHECK (reserved_size > 0),
  actual_size INTEGER,
  status TEXT NOT NULL CHECK (status IN ('pending','uploaded','committed','released','expired')),
  meta_json TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('59b32d25-4c9a-434a-8594-365fb1b25c24','d34f6abe-03be-45c1-8362-b1ca2783d282','43b3cf25-47d4-4719-ab82-4253e8fc2ffc','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/43b3cf25-47d4-4719-ab82-4253e8fc2ffc',1021618,1021618,'committed','{"filename":"20261016_175431_Uji_coba_001.jpg","childName":"Uji coba","className":"","activityName":"","note":"","capturedAt":1792148071863,"savedAt":1792148087389,"mime":"image/jpeg","sha256":"32e0399eb09efc4452d694e0d8f3965137460032ef2ec89878bb21d376c8a975","deviceId":"c76f7bbe-5fca-484f-82b7-c384bc118efa","deviceLabel":"","kind":"photo"}',1792148088994,1792148988994);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('27fa4ac8-2b68-44ba-a202-129340ae7aef','d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/c312538c-aa55-4d03-8cb2-044de6e6931d',2515858,2515858,'released','{"filename":"20261016_195347_Ok_cehck_001.jpg","childName":"Ok cehck","className":"","activityName":"","note":"","capturedAt":1792155227294,"savedAt":1792155232569,"mime":"image/jpeg","sha256":"26c58031905b77eff1dc4078f902b73062ffc8a5dd7cd74d53188c62ebb09e35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792155234633,1792156134633);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('63c6c477-4082-4667-887c-fc398a60b803','d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/c312538c-aa55-4d03-8cb2-044de6e6931d',2515858,2515858,'released','{"filename":"20261016_195347_Ok_cehck_001.jpg","childName":"Ok cehck","className":"","activityName":"","note":"","capturedAt":1792155227294,"savedAt":1792155232569,"mime":"image/jpeg","sha256":"26c58031905b77eff1dc4078f902b73062ffc8a5dd7cd74d53188c62ebb09e35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792155269637,1792156169637);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('6ebdb232-e39e-4481-a352-fb9ba7ff2c96','d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/c312538c-aa55-4d03-8cb2-044de6e6931d',2515858,2515858,'released','{"filename":"20261016_195347_Ok_cehck_001.jpg","childName":"Ok cehck","className":"","activityName":"","note":"","capturedAt":1792155227294,"savedAt":1792155232569,"mime":"image/jpeg","sha256":"26c58031905b77eff1dc4078f902b73062ffc8a5dd7cd74d53188c62ebb09e35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792155303431,1792156203431);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('c28e21a6-0496-4288-8ea7-1e0b3a494245','d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/c312538c-aa55-4d03-8cb2-044de6e6931d',2515858,2515858,'released','{"filename":"20261016_195347_Ok_cehck_001.jpg","childName":"Ok cehck","className":"","activityName":"","note":"","capturedAt":1792155227294,"savedAt":1792155232569,"mime":"image/jpeg","sha256":"26c58031905b77eff1dc4078f902b73062ffc8a5dd7cd74d53188c62ebb09e35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792155332634,1792156232634);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('5a3d3770-0c0b-4fbf-9450-7b149e9d5489','d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/c312538c-aa55-4d03-8cb2-044de6e6931d',2515858,2515858,'released','{"filename":"20261016_195347_Ok_cehck_001.jpg","childName":"Ok cehck","className":"","activityName":"","note":"","capturedAt":1792155227294,"savedAt":1792155232569,"mime":"image/jpeg","sha256":"26c58031905b77eff1dc4078f902b73062ffc8a5dd7cd74d53188c62ebb09e35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792155424619,1792156324619);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('d7799fae-adbb-4550-bce9-aa129c6ad14d','d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/c312538c-aa55-4d03-8cb2-044de6e6931d',2515858,2515858,'committed','{"filename":"20261016_195347_Ok_cehck_001.jpg","childName":"Ok cehck","className":"","activityName":"","note":"","capturedAt":1792155227294,"savedAt":1792155232569,"mime":"image/jpeg","sha256":"26c58031905b77eff1dc4078f902b73062ffc8a5dd7cd74d53188c62ebb09e35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792155476206,1792156376206);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('ed8169dc-ab7f-403f-9520-71cc732dad38','d34f6abe-03be-45c1-8362-b1ca2783d282','cbe57186-c2a8-446e-b613-3970d65c6799','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/cbe57186-c2a8-446e-b613-3970d65c6799',2378682,2378682,'committed','{"filename":"20261016_202056_Tesy_001.jpg","childName":"Tesy","className":"","activityName":"","note":"","capturedAt":1792156856994,"savedAt":1792156861329,"mime":"image/jpeg","sha256":"e1d0f4bf68e855f36a8017b88ef1a84b43d6fdf01f2ae935af312706f8fc2ba1","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792156865152,1792157765152);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('d07ff0b9-f14f-473d-afb0-814a259ab492','d34f6abe-03be-45c1-8362-b1ca2783d282','a2c65fd5-f5d3-4404-9988-f60bb30b212f','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/a2c65fd5-f5d3-4404-9988-f60bb30b212f',2634405,2634405,'committed','{"filename":"20261016_202415_Ok_ccjdk_001.jpg","childName":"Ok ccjdk","className":"","activityName":"","note":"","capturedAt":1792157055399,"savedAt":1792157059919,"mime":"image/jpeg","sha256":"fb89eae2b7b2d53c4ca7d7daa690655e9e7daf6a5586772d73c3b589bfadcd35","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792157063089,1792157963089);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('24c43aae-48a4-4029-aab8-96a1ca250da3','d34f6abe-03be-45c1-8362-b1ca2783d282','9e5225a1-a751-4bec-a2b3-56cef1ad6c1b','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/9e5225a1-a751-4bec-a2b3-56cef1ad6c1b',2798954,2798954,'committed','{"filename":"20261016_222055_Test_video_001.mp4","childName":"Test video","className":"","activityName":"","note":"","capturedAt":1792164055296,"savedAt":1792164071961,"mime":"video/mp4","sha256":"13e07ffbec969d9a6e736060675663f2b97c759fcf28f237f03e853d285c3816","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"video"}',1792164075833,1792164975833);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('961f21c4-9fc2-4b4d-a801-8a847dec50e9','d34f6abe-03be-45c1-8362-b1ca2783d282','461dce41-e7f9-4795-b4d6-0b2a7fd7b387','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/461dce41-e7f9-4795-b4d6-0b2a7fd7b387',2778869,2778869,'committed','{"filename":"20261016_225217_Tetst_001.jpg","childName":"Tetst","className":"","activityName":"","note":"","capturedAt":1792165937700,"savedAt":1792165942244,"mime":"image/jpeg","sha256":"dbda1ec0b6495f09a184805be09fadb8108d5305c240f7d529748440601970e0","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792165944212,1792166844212);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('54651719-a388-4559-b8a2-007d8a4085e2','d34f6abe-03be-45c1-8362-b1ca2783d282','24aa48d5-a0e2-45d8-ba87-99b9afa95816','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/24aa48d5-a0e2-45d8-ba87-99b9afa95816',2681402,2681402,'committed','{"filename":"20261016_225332_I_uh_h_001.jpg","childName":"I uh h","className":"","activityName":"","note":"","capturedAt":1792166012863,"savedAt":1792166016431,"mime":"image/jpeg","sha256":"eb2fccb00dfcfb78345a90d31248db5ce4227c536f89420a895596ba99caf804","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792166019550,1792166919550);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('7e0d3ace-84c4-4ec3-81d1-8084f23c53bd','d34f6abe-03be-45c1-8362-b1ca2783d282','8b813d95-53a3-44e5-8c90-564bc269d4db','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/8b813d95-53a3-44e5-8c90-564bc269d4db',2687905,2687905,'committed','{"filename":"20261017_051440_Ok_siap_001.jpg","childName":"Ok siap","className":"","activityName":"","note":"","capturedAt":1792188880303,"savedAt":1792188893152,"mime":"image/jpeg","sha256":"c9c02c828c6c4056bb5dfc7d74f7cece11f160a1757996769dd08a373ff1adb7","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792188894576,1792189794576);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('480af545-b07e-434a-bee8-a30703bed880','d34f6abe-03be-45c1-8362-b1ca2783d282','acceff88-a07b-4983-8b8c-5cb6a46bb0c7','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/acceff88-a07b-4983-8b8c-5cb6a46bb0c7',2175680,2175680,'committed','{"filename":"20261017_052330_Door_001.jpg","childName":"Door","className":"","activityName":"","note":"","capturedAt":1792189410125,"savedAt":1792189414245,"mime":"image/jpeg","sha256":"4e341a636752a1608e90bcd913b13f459c7676317913c8ef65ba8d50c83d00e5","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792189415365,1792190315365);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('3e742ca8-2c29-4774-8bbf-27b892418f51','d34f6abe-03be-45c1-8362-b1ca2783d282','090f8cf8-8299-493f-92b6-bc985b0413e4','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/090f8cf8-8299-493f-92b6-bc985b0413e4',3032252,3032252,'committed','{"filename":"20261017_052407_Hold_On_001.jpg","childName":"Hold On","className":"","activityName":"","note":"","capturedAt":1792189447788,"savedAt":1792189454660,"mime":"image/jpeg","sha256":"2b61911f189e6d0aa3c3063abea9176280620d255961990df2479077e64e7ba4","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792189455508,1792190355508);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('fba4c7c6-54f8-4dd5-9083-e6a1dcc4cefb','d34f6abe-03be-45c1-8362-b1ca2783d282','6f334602-de7c-4ac3-9bc4-fa73ad4bf58c','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/6f334602-de7c-4ac3-9bc4-fa73ad4bf58c',2781157,2781157,'committed','{"filename":"20261017_052859_Table_001.jpg","childName":"Table","className":"","activityName":"","note":"","capturedAt":1792189739060,"savedAt":1792189743381,"mime":"image/jpeg","sha256":"7fba3452ef0cc67e92e5ab73866191301c51391b29c21456c3f7ef793b9be973","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792189747700,1792190647700);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('19666c1b-a89f-45d7-9367-59317dc9be09','d34f6abe-03be-45c1-8362-b1ca2783d282','6c97fa8f-fe11-49ba-a064-722e05ee7332','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/6c97fa8f-fe11-49ba-a064-722e05ee7332',2612181,2612181,'committed','{"filename":"20261017_055447_Nice_001.jpg","childName":"Nice","className":"","activityName":"","note":"","capturedAt":1792191287080,"savedAt":1792191291074,"mime":"image/jpeg","sha256":"f64a2fdefddea97e306615e48a2d978c1ecad7ecc149d768f4f80ed5edf75bb0","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792194740119,1792195640119);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('4ef8c226-b5d4-4bc3-a8ce-fc4c3e1033e7','d34f6abe-03be-45c1-8362-b1ca2783d282','114b64b7-4d39-40f7-8332-5f58be1b44e8','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/114b64b7-4d39-40f7-8332-5f58be1b44e8',1662185,1662185,'committed','{"filename":"20261017_055513_Ok_siap_001.mp4","childName":"Ok siap","className":"","activityName":"","note":"","capturedAt":1792191313610,"savedAt":1792191318098,"mime":"video/mp4","sha256":"1131a128a44682b29f1bc2c76484ac3f37e87fa0ac34c5a030ddf994b1759024","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"video"}',1792194755801,1792195655801);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('aab988af-8cdb-44a2-8f39-eca0724838fa','d34f6abe-03be-45c1-8362-b1ca2783d282','872abeab-8eb5-4c36-8478-aef1af7be045','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/872abeab-8eb5-4c36-8478-aef1af7be045',2780910,2780910,'committed','{"filename":"20261017_065325_Ok_001.jpg","childName":"Ok","className":"","activityName":"","note":"","capturedAt":1792194805847,"savedAt":1792194811676,"mime":"image/jpeg","sha256":"10ee980b756e8a9efcb44d7d1ef8e805db020c3a4f3f99aadcb191af3485b236","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792194813098,1792195713098);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('6336fa4b-0d12-4114-a144-c71d067fee34','d34f6abe-03be-45c1-8362-b1ca2783d282','9d15ddba-4d7c-47c7-b01b-b0f9aa9a0b44','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/9d15ddba-4d7c-47c7-b01b-b0f9aa9a0b44',1055823,1055823,'committed','{"filename":"20261017_080713_Okay_001.jpg","childName":"Okay","className":"","activityName":"","note":"","capturedAt":1792199233976,"savedAt":1792199237778,"mime":"image/jpeg","sha256":"3555f66a3a98a96268da68adc871154ed65fe93b9008a875c369c708e0cf33d9","deviceId":"d91853e9-6211-4e11-8794-8ddca3da9acb","deviceLabel":"","kind":"photo"}',1792199239504,1792200139504);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('101e618f-98b0-4bdd-bac4-67bc668f5736','d34f6abe-03be-45c1-8362-b1ca2783d282','b1cb99e8-2b09-4f3a-a6ff-b033d307481a','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/b1cb99e8-2b09-4f3a-a6ff-b033d307481a',863916,863916,'committed','{"filename":"20261017_083914_LINTANG_EUNA_SALSABILA_KELAS_6B_001.jpg","childName":"LINTANG EUNA SALSABILA","className":"KELAS 6B","activityName":"Guru","note":"","capturedAt":1792201154831,"savedAt":1792201173685,"mime":"image/jpeg","sha256":"12fd1e8d59879a853ee9fe38ccd7d36079d4ee03118c37c84803c8e0b561bd65","deviceId":"d91853e9-6211-4e11-8794-8ddca3da9acb","deviceLabel":"","kind":"photo"}',1792201176068,1792202076068);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('91983abd-a5dc-4e86-b343-f5c1f119007c','d34f6abe-03be-45c1-8362-b1ca2783d282','a9a19724-0be6-4d9d-871f-2f20fd95904b','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/a9a19724-0be6-4d9d-871f-2f20fd95904b',1591200,1591200,'committed','{"filename":"20261018_081205_Ok_001.jpg","childName":"Ok","className":"","activityName":"","note":"","capturedAt":1792285925958,"savedAt":1792285930518,"mime":"image/jpeg","sha256":"17403dee20450842eabb70f6838e3ca9434e7793656eed7a48530fb97a93caef","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792285931415,1792286831415);
INSERT INTO "upload_reservations" ("id","account_id","photo_id","r2_key","reserved_size","actual_size","status","meta_json","created_at","expires_at") VALUES('4faece2c-a4bd-466a-94d2-e1d6f37426ea','d34f6abe-03be-45c1-8362-b1ca2783d282','edc50bbd-206b-4ad8-8b5c-5ded71c6bb9c','photos/d34f6abe-03be-45c1-8362-b1ca2783d282/edc50bbd-206b-4ad8-8b5c-5ded71c6bb9c',801325,801325,'committed','{"filename":"20261018_091538_Pengajian_Yayasan_001.jpg","childName":"Pengajian Yayasan","className":"","activityName":"Pengajian Yayasan","note":"","capturedAt":1792289738934,"savedAt":1792289755082,"mime":"image/jpeg","sha256":"6d42205ef9ae506249156081ed91eeec1a6f2bc4ab0f9a5b39d119cc0ca79593","deviceId":"98007085-2668-4d40-82b8-4814062fa813","deviceLabel":"","kind":"photo"}',1792289755568,1792290655568);
CREATE TABLE login_attempts (
  key TEXT NOT NULL,
  at INTEGER NOT NULL
);
INSERT INTO "login_attempts" ("key","at") VALUES('admin:user:ujikomp',1792197953476);
INSERT INTO "login_attempts" ("key","at") VALUES('admin:ip:36.76.86.231',1792197953476);
CREATE TABLE audit_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT,
  type TEXT NOT NULL,
  at INTEGER NOT NULL,
  detail TEXT
);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(1,NULL,'admin_login',1792119656821,'ujicf');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(2,NULL,'admin_login_fail',1792119714711,'ujicf');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(3,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','login',1792123543456,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(4,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','photo_upload',1792123545215,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(5,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','video_upload',1792123565908,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(6,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','photo_delete',1792123567843,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(7,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','photo_delete',1792123569911,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(8,'d34f6abe-03be-45c1-8362-b1ca2783d282','login',1792147737273,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(9,'d34f6abe-03be-45c1-8362-b1ca2783d282','login',1792148034349,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(10,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792148097313,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(11,'d34f6abe-03be-45c1-8362-b1ca2783d282','login',1792155180466,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(12,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792155500024,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(13,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792156886399,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(14,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792157081391,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(15,'41e53eb1-fc5f-4a3b-8e94-1b7223613c31','login',1792159049623,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(16,'41e53eb1-fc5f-4a3b-8e94-1b7223613c31','photo_upload',1792159060323,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(17,'41e53eb1-fc5f-4a3b-8e94-1b7223613c31','photo_delete',1792159063693,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(18,NULL,'admin_login',1792160788948,'ujisys');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(19,NULL,'admin_login_fail',1792160818788,'ujisys');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(20,NULL,'admin_login',1792161580421,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(21,NULL,'admin_branding_name',1792161651074,'admin:FOCAS - Furqoona Official Camera System');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(22,NULL,'admin_branding_name',1792161673598,'admin:FOCAS - Furqoona Official Camera System');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(23,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792164019476,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(24,'d34f6abe-03be-45c1-8362-b1ca2783d282','video_upload',1792164097333,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(25,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792165036328,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(26,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792165040566,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(27,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792165044610,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(28,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792165049099,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(29,NULL,'admin_branding_name',1792165335010,'admin:FOCAS');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(30,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792165949699,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(31,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792166026283,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(32,NULL,'admin_login',1792188770591,'ujicek');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(33,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792188901101,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(34,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792189418156,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(35,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792189457977,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(36,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792189750529,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(37,NULL,'admin_login',1792189766618,'ujicek');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(38,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792194755533,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(39,'d34f6abe-03be-45c1-8362-b1ca2783d282','video_upload',1792194762674,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(40,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792194824361,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(41,'d34f6abe-03be-45c1-8362-b1ca2783d282','login',1792196507888,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(42,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792197485146,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(43,NULL,'admin_login',1792197800705,'ujikomp');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(44,NULL,'admin_compression',1792197801072,'ujikomp:cf9df948-7d61-428b-a8f5-035e0f5820ab:high');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(45,NULL,'admin_compression',1792197801215,'ujikomp:cf9df948-7d61-428b-a8f5-035e0f5820ab:medium');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(46,NULL,'admin_login_fail',1792197953524,'ujikomp');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(47,NULL,'admin_login',1792198038159,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(48,'d34f6abe-03be-45c1-8362-b1ca2783d282','login',1792198823855,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(49,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792199243825,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(50,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792201184778,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(51,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792282567707,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(52,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284925661,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(53,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284928925,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(54,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284931866,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(55,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284935093,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(56,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284938119,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(57,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284941690,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(58,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284946941,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(59,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284950385,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(60,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_delete',1792284952842,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(61,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792285933894,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(62,NULL,'admin_login',1792288391588,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(63,NULL,'admin_branding_icon',1792288411899,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(64,NULL,'admin_branding_icon',1792288412233,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(65,NULL,'admin_branding_name',1792288414326,'admin:FOCAS');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(66,NULL,'admin_branding_name',1792288509231,'admin:FOCAS');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(67,NULL,'admin_branding_name',1792289144430,'admin:Focas');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(68,'d34f6abe-03be-45c1-8362-b1ca2783d282','photo_upload',1792289769034,NULL);
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(69,NULL,'admin_branding_icon',1792291594609,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(70,NULL,'admin_branding_icon',1792291594881,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(71,NULL,'admin_branding_name',1792291596480,'admin:Focas');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(72,NULL,'admin_branding_name',1792291600127,'admin:Focas');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(73,NULL,'admin_branding_icon',1792291825225,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(74,NULL,'admin_branding_icon',1792291825604,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(75,NULL,'admin_branding_name',1792291827144,'admin:Focas');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(76,NULL,'admin_branding_icon',1792292677081,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(77,NULL,'admin_branding_icon',1792292677433,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(78,NULL,'admin_branding_name',1792292697102,'admin:Focas');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(79,NULL,'admin_branding_icon',1792293037234,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(80,NULL,'admin_branding_icon',1792293038013,'admin');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(81,NULL,'admin_branding_name',1792293039369,'admin:Focas');
INSERT INTO "audit_events" ("id","account_id","type","at","detail") VALUES(82,NULL,'admin_branding_name',1792293041836,'admin:Focas');
CREATE TABLE photo_changes (
  seq INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT NOT NULL,
  photo_id TEXT NOT NULL,
  at INTEGER NOT NULL
);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(9,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','a960445d-4eaa-4495-a9c6-fda5ffa81ba0',1792123567000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(10,'edc3e487-eb77-4f9f-9ebb-30bee40e7b07','57d4074a-eae2-4727-b1dc-4e40242aeaa7',1792123569000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(11,'d34f6abe-03be-45c1-8362-b1ca2783d282','0d4c6cc2-6cb8-434b-9c20-dd6b38d700db',1792123894000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(12,'d34f6abe-03be-45c1-8362-b1ca2783d282','1a26f437-063c-46de-affa-e620a3408fa7',1792123894000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(13,'d34f6abe-03be-45c1-8362-b1ca2783d282','17b41cd2-6142-4910-8d8e-df6e40a85205',1792123894000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(14,'d34f6abe-03be-45c1-8362-b1ca2783d282','049587a4-4333-47f2-a7b1-efc1c262227e',1792123894000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(15,'cf9df948-7d61-428b-a8f5-035e0f5820ab','937c4e62-d7b4-4cd3-9d3e-496c8aecd831',1792123894000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(16,'cf9df948-7d61-428b-a8f5-035e0f5820ab','76c90a62-0b57-4f6b-88cd-f1a4ba312103',1792123894000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(22,'41e53eb1-fc5f-4a3b-8e94-1b7223613c31','2596903f-2263-44aa-83be-5d3bb2029bdc',1792159063000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(23,'d34f6abe-03be-45c1-8362-b1ca2783d282','a2c65fd5-f5d3-4404-9988-f60bb30b212f',1792164019000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(25,'d34f6abe-03be-45c1-8362-b1ca2783d282','cbe57186-c2a8-446e-b613-3970d65c6799',1792165036000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(26,'d34f6abe-03be-45c1-8362-b1ca2783d282','43b3cf25-47d4-4719-ab82-4253e8fc2ffc',1792165040000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(27,'d34f6abe-03be-45c1-8362-b1ca2783d282','9e5225a1-a751-4bec-a2b3-56cef1ad6c1b',1792165044000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(28,'d34f6abe-03be-45c1-8362-b1ca2783d282','c312538c-aa55-4d03-8cb2-044de6e6931d',1792165048000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(38,'d34f6abe-03be-45c1-8362-b1ca2783d282','090f8cf8-8299-493f-92b6-bc985b0413e4',1792197485000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(41,'d34f6abe-03be-45c1-8362-b1ca2783d282','461dce41-e7f9-4795-b4d6-0b2a7fd7b387',1792282567000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(42,'d34f6abe-03be-45c1-8362-b1ca2783d282','24aa48d5-a0e2-45d8-ba87-99b9afa95816',1792284925000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(43,'d34f6abe-03be-45c1-8362-b1ca2783d282','8b813d95-53a3-44e5-8c90-564bc269d4db',1792284928000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(44,'d34f6abe-03be-45c1-8362-b1ca2783d282','acceff88-a07b-4983-8b8c-5cb6a46bb0c7',1792284931000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(45,'d34f6abe-03be-45c1-8362-b1ca2783d282','6f334602-de7c-4ac3-9bc4-fa73ad4bf58c',1792284935000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(46,'d34f6abe-03be-45c1-8362-b1ca2783d282','6c97fa8f-fe11-49ba-a064-722e05ee7332',1792284938000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(47,'d34f6abe-03be-45c1-8362-b1ca2783d282','114b64b7-4d39-40f7-8332-5f58be1b44e8',1792284941000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(48,'d34f6abe-03be-45c1-8362-b1ca2783d282','872abeab-8eb5-4c36-8478-aef1af7be045',1792284946000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(49,'d34f6abe-03be-45c1-8362-b1ca2783d282','9d15ddba-4d7c-47c7-b01b-b0f9aa9a0b44',1792284950000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(50,'d34f6abe-03be-45c1-8362-b1ca2783d282','b1cb99e8-2b09-4f3a-a6ff-b033d307481a',1792284952000);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(51,'d34f6abe-03be-45c1-8362-b1ca2783d282','a9a19724-0be6-4d9d-871f-2f20fd95904b',1792285933884);
INSERT INTO "photo_changes" ("seq","account_id","photo_id","at") VALUES(54,'d34f6abe-03be-45c1-8362-b1ca2783d282','edc50bbd-206b-4ad8-8b5c-5ded71c6bb9c',1792289827529);
CREATE TABLE admins (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  iterations INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);
INSERT INTO "admins" ("id","username","password_hash","salt","iterations","created_at") VALUES('a7e38de9-6557-4ecc-995d-5534dc8934e2','admin','580f67ba076fbc95c65c308ffaff4b126d9c8d5983653b6f8ecf6688fb3bd446','38bf726679b83b630c34d8b43fb550ba',100000,1791865883793);
INSERT INTO "admins" ("id","username","password_hash","salt","iterations","created_at") VALUES('85b7159f-958d-4903-bc7c-a2fa0f6830e9','ujidiag','2fedb97701165ee2863320b1928c6887072b1efd593def42c6ce7c3583d79c81','3f9ff9047db42c913e4403efc3c6ce6d',100000,1792144180474);
CREATE TABLE admin_sessions (
  id TEXT PRIMARY KEY,
  admin_id TEXT NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
INSERT INTO "admin_sessions" ("id","admin_id","created_at","expires_at") VALUES('b6be1363b6938d76c6ab389d7c06978dfbab45e157c261d3c5c0bf759ab4eea0','a7e38de9-6557-4ecc-995d-5534dc8934e2',1792288391600,1792317191600);
CREATE TABLE projects (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  name_key TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'per_anak' CHECK (type IN ('per_anak','per_anak_catatan','umum')),
  created_at INTEGER NOT NULL,
  UNIQUE (account_id, name_key)
);
INSERT INTO "projects" ("id","account_id","name","name_key","type","created_at") VALUES('5a89fc02-4cbe-4620-91f4-c895e44cd2b2','d34f6abe-03be-45c1-8362-b1ca2783d282','Alamat Anak','alamat anak','per_anak_catatan',1792288595428);
INSERT INTO "projects" ("id","account_id","name","name_key","type","created_at") VALUES('efa70791-2e12-4114-913c-aa6458f36e39','d34f6abe-03be-45c1-8362-b1ca2783d282','Kolam Renang','kolam renang','umum',1792288595607);
INSERT INTO "projects" ("id","account_id","name","name_key","type","created_at") VALUES('75a3cbce-9de1-431d-985f-99f9a1fb3f4f','d34f6abe-03be-45c1-8362-b1ca2783d282','Pengajian Yayasan 101826 (Masjid Taqwa Salamsari)','pengajian yayasan 101826 (masjid taqwa salamsari)','umum',1792289794058);
CREATE TABLE shutter_commands (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL,
  taken INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE branding (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  app_name TEXT NOT NULL DEFAULT 'Sekolah Lens',
  updated_at INTEGER NOT NULL DEFAULT 1
);
INSERT INTO "branding" ("id","app_name","updated_at") VALUES(1,'Focas',1792293041825);
CREATE TABLE share_albums (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  workspace_id TEXT NOT NULL,
  pin_hash TEXT,
  pin_attempts INTEGER NOT NULL DEFAULT 0,
  pin_locked_until INTEGER,
  expires_at INTEGER,
  created_by TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL,
  revoked INTEGER NOT NULL DEFAULT 0
);
INSERT INTO "share_albums" ("id","title","workspace_id","pin_hash","pin_attempts","pin_locked_until","expires_at","created_by","created_at","revoked") VALUES('G2WgjvpPLk8-N2EUFH_tqg','Test','d34f6abe-03be-45c1-8362-b1ca2783d282','462492c17fb831ce350218e83506ec5e:b54e451128f6627f60884d0e9b9ff55bee83c0e8d696098061e80de504bbade1',0,NULL,NULL,'staff',1792306687259,0);
CREATE TABLE share_items (
  album_id TEXT NOT NULL,
  photo_id TEXT NOT NULL,
  pos INTEGER NOT NULL DEFAULT 0,
  added_at INTEGER NOT NULL,
  PRIMARY KEY (album_id, photo_id)
);
INSERT INTO "share_items" ("album_id","photo_id","pos","added_at") VALUES('G2WgjvpPLk8-N2EUFH_tqg','edc50bbd-206b-4ad8-8b5c-5ded71c6bb9c',0,1792306687259);
INSERT INTO "share_items" ("album_id","photo_id","pos","added_at") VALUES('G2WgjvpPLk8-N2EUFH_tqg','a9a19724-0be6-4d9d-871f-2f20fd95904b',1,1792306687259);
DELETE FROM sqlite_sequence;
INSERT INTO "sqlite_sequence" ("name","seq") VALUES('d1_migrations',7);
INSERT INTO "sqlite_sequence" ("name","seq") VALUES('audit_events',82);
INSERT INTO "sqlite_sequence" ("name","seq") VALUES('photo_changes',54);
CREATE INDEX idx_sessions_account ON sessions(account_id);
CREATE INDEX idx_photos_captured ON photos(account_id, captured_at DESC);
CREATE UNIQUE INDEX idx_reservations_active ON upload_reservations(account_id, photo_id) WHERE status IN ('pending','uploaded');
CREATE INDEX idx_reservations_expiry ON upload_reservations(account_id, status, expires_at);
CREATE INDEX idx_login_attempts ON login_attempts(key, at);
CREATE INDEX idx_audit_account ON audit_events(account_id, at);
CREATE INDEX idx_photo_changes_account ON photo_changes(account_id, seq);
CREATE INDEX idx_shutter_account ON shutter_commands(account_id, taken, expires_at);
CREATE INDEX idx_share_albums_ws ON share_albums (workspace_id, created_at DESC);
CREATE INDEX idx_share_items_album ON share_items (album_id, pos);
CREATE TRIGGER trg_photos_ins AFTER INSERT ON photos
BEGIN
  INSERT INTO photo_changes(account_id, photo_id, at) VALUES (NEW.account_id, NEW.id, NEW.updated_at);
END;
CREATE TRIGGER trg_photos_upd AFTER UPDATE ON photos
BEGIN
  INSERT INTO photo_changes(account_id, photo_id, at) VALUES (NEW.account_id, NEW.id, NEW.updated_at);
END;
CREATE TRIGGER trg_photos_del AFTER DELETE ON photos
BEGIN
  INSERT INTO photo_changes(account_id, photo_id, at) VALUES (OLD.account_id, OLD.id, CAST(strftime('%s','now') AS INTEGER) * 1000);
END;
