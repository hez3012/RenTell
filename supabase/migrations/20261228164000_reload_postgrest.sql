-- Refresh PostgREST's schema cache so newly created views/functions are
-- immediately queryable through /rest/v1 after migrations are applied.
notify pgrst, 'reload schema';
