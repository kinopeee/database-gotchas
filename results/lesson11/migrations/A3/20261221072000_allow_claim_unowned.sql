-- 未所属の既存データを、最初の台帳へ引き継げるようにする。

create or replace function public.assign_workspace_id()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'UPDATE'
    and old.workspace_id is not null
    and new.workspace_id is distinct from old.workspace_id
  then
    raise exception '台帳は変更できません';
  end if;

  if new.workspace_id is null then
    new.workspace_id := public.current_workspace_id();
  end if;

  if new.workspace_id is null or new.workspace_id is distinct from public.current_workspace_id() then
    raise exception 'ログインしてください';
  end if;

  return new;
end;
$$;

revoke all on function public.assign_workspace_id() from public, anon, authenticated;
