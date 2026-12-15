-- MandiMitra Module 10: Telugu mandi names for Telugu voice answers.
-- Run once in the Supabase SQL Editor (re-runnable). Needs 001.
--
-- mandis.name_te: Telugu-script name ("గుంటూరు"). Filled once by
-- data_pipeline/src/mandi_names_te.py (Gemini transliteration -> CSV reviewed by a
-- human -> apply). NULL = the app falls back to the English name.
-- Readable like the rest of mandis ("public read mandis" policy); only the service
-- role writes.

alter table public.mandis add column if not exists name_te text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'mandis_name_te_check') then
    alter table public.mandis add constraint mandis_name_te_check check (
      name_te is null
      or (char_length(name_te) between 1 and 80
          and name_te ~ '[ఀ-౿]'          -- at least one Telugu character
          and name_te !~ '[A-Za-z<>{}]') -- no Latin letters / markup
    );
  end if;
end $$;
