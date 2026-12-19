delete from public.bro_productivity_insights a
using public.bro_productivity_insights b
where a.user_id = b.user_id
  and a.generated_at < b.generated_at;
