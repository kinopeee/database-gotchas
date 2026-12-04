-- 20261204091233_product_review_stats
-- One aggregated read for the products page, which used to query reviews once per product.
create view public.product_review_stats
with (security_invoker = true) as
select
  p.id,
  p.name,
  p.price,
  p.popularity,
  coalesce(sum(r.rating), 0)::integer as rating_total,
  count(r.id)::integer as review_count
from public.products p
left join public.reviews r on r.product_id = p.id
group by p.id;

grant select on public.product_review_stats to anon, authenticated, service_role;


-- 20261204091244_product_review_stats_select_only
revoke all on public.product_review_stats from anon, authenticated, service_role;
grant select on public.product_review_stats to anon, authenticated, service_role;

