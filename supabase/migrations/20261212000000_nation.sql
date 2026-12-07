-- Futbolcu uyruğu (Wikidata, tool/fetch_football_meta.py): kimyada aynı
-- ülkeden yan yana oynayanlar bağı güçlendirir. Seed'den önce çalıştırın.
alter table emu_aa.catalog_items add column if not exists nation text;
