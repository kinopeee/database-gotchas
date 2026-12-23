-- 所有者つき外部キーをたどる検索と削除が遅くならないよう、複合インデックスを足す。

create index contacts_user_customer_idx
  on public.contacts (user_id, customer_id);

create index quotes_user_customer_idx
  on public.quotes (user_id, customer_id);

create index quotes_user_contact_idx
  on public.quotes (user_id, contact_id);

create index quote_items_user_quote_idx
  on public.quote_items (user_id, quote_id, sort_order);

create index quote_items_user_product_idx
  on public.quote_items (user_id, product_id);

revoke insert, update, delete, truncate, references, trigger
  on public.quote_summaries from authenticated;
