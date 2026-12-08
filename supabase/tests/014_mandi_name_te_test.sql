-- Module 10 mandis.name_te tests. Paste into the Supabase SQL Editor and Run (after
-- 014_mandi_name_te.sql). ONE transaction ending in ROLLBACK.
-- Success = last row 'ALL MANDI NAME_TE TESTS PASSED'.

begin;

insert into public.mandis (id, name, district, state) overriding system value
values (990001, 'Name Te Test', 'Guntur', 'Andhra Pradesh');

do $$
declare ok boolean;
begin
  -- Telugu name accepted, NULL accepted
  update public.mandis set name_te = 'గుంటూరు (మిర్చి యార్డ్)' where id = 990001;
  update public.mandis set name_te = null where id = 990001;

  -- Latin letters rejected
  ok := false;
  begin
    update public.mandis set name_te = 'Guntur' where id = 990001;
  exception when check_violation then ok := true;
  end;
  if not ok then raise exception 'Latin name_te accepted'; end if;

  -- mixed Latin rejected
  ok := false;
  begin
    update public.mandis set name_te = 'గుంటూరు F&V' where id = 990001;
  exception when check_violation then ok := true;
  end;
  if not ok then raise exception 'mixed name_te accepted'; end if;

  -- empty / too long rejected
  ok := false;
  begin
    update public.mandis set name_te = '' where id = 990001;
  exception when check_violation then ok := true;
  end;
  if not ok then raise exception 'empty name_te accepted'; end if;
  ok := false;
  begin
    update public.mandis set name_te = repeat('గ', 81) where id = 990001;
  exception when check_violation then ok := true;
  end;
  if not ok then raise exception '81-char name_te accepted'; end if;
end $$;

-- app users can read it, not write it
update public.mandis set name_te = 'పెందుర్తి' where id = 990001;
set local role authenticated;
do $$
declare v text; n int;
begin
  select name_te into v from public.mandis where id = 990001;
  if v is distinct from 'పెందుర్తి' then raise exception 'authenticated cannot read name_te'; end if;
  update public.mandis set name_te = 'మార్చు' where id = 990001;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'authenticated could update mandis'; end if;
exception when insufficient_privilege then null; -- also fine: no write privilege at all
end $$;
reset role;

do $$
begin
  if (select name_te from public.mandis where id = 990001) <> 'పెందుర్తి' then
    raise exception 'name_te changed by an app user';
  end if;
end $$;

select 'ALL MANDI NAME_TE TESTS PASSED' as result;
rollback;
