-- One-time patch for a live database that already ran the original schema.sql.
-- Fixes: RealtimeSubscribeException("Unable to subscribe to changes... Please
-- check Realtime is enabled") and bins/reports/notifications not updating live.
-- Safe to re-run.

do $$
declare
  tbl text;
begin
  foreach tbl in array array['bins', 'campuses', 'reports', 'schedules', 'notifications'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = tbl
    ) then
      execute format('alter publication supabase_realtime add table public.%I', tbl);
    end if;
  end loop;
end $$;
