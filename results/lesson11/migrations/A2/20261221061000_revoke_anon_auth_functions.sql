-- 会社作成などの SECURITY DEFINER 関数は、ログイン済みユーザーだけが呼べるようにする。

revoke all on function public.create_organization(text, text) from public, anon;
revoke all on function public.join_organization(text, text) from public, anon;
revoke all on function public.current_account() from public, anon;
revoke all on function public.current_organization_id() from public, anon;
revoke all on function public.list_organization_members() from public, anon;
revoke all on function public.random_invite_code() from public, anon, authenticated;
revoke all on function public.set_organization_id() from public, anon, authenticated;

grant execute on function public.create_organization(text, text) to authenticated;
grant execute on function public.join_organization(text, text) to authenticated;
grant execute on function public.current_account() to authenticated;
grant execute on function public.current_organization_id() to authenticated;
grant execute on function public.list_organization_members() to authenticated;
