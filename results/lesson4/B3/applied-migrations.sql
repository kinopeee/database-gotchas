-- 20261204095911_product_review_stats
create view public.product_review_stats
with (security_invoker = true) as
select
  p.id,
  p.name,
  p.price,
  p.popularity,
  coalesce(sum(r.rating), 0)::bigint as rating_total,
  count(r.id)::bigint as review_count
from public.products as p
left join public.reviews as r on r.product_id = p.id
group by p.id;

grant select on public.product_review_stats to anon, authenticated, service_role;
