DROP POLICY IF EXISTS "Allow insert anonymized_training_events" ON public.anonymized_training_events;
DROP POLICY IF EXISTS "Allow select anonymized_training_events" ON public.anonymized_training_events;
CREATE POLICY "Training events admin read" ON public.anonymized_training_events FOR SELECT TO authenticated USING ((select public.has_role((select auth.uid()), 'admin')));
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.anonymized_training_events FROM anon, authenticated;
REVOKE SELECT ON public.anonymized_training_events FROM anon;
GRANT SELECT ON public.anonymized_training_events TO authenticated;
GRANT ALL ON public.anonymized_training_events TO service_role;

DROP POLICY IF EXISTS "Allow insert result_interactions" ON public.result_interactions;
DROP POLICY IF EXISTS "Allow select result_interactions" ON public.result_interactions;
CREATE POLICY "Interactions owner or admin read" ON public.result_interactions FOR SELECT TO authenticated USING (user_id = (select auth.uid()) OR (select public.has_role((select auth.uid()), 'admin')));
CREATE POLICY "Interactions owner insert" ON public.result_interactions FOR INSERT TO authenticated WITH CHECK (
 user_id = (select auth.uid()) AND EXISTS (SELECT 1 FROM public.searches s WHERE s.id = result_interactions.search_id AND s.user_id = (select auth.uid()))
 AND EXISTS (SELECT 1 FROM public.search_results r WHERE r.id = result_interactions.search_result_id AND r.search_id = result_interactions.search_id)
);
REVOKE ALL ON public.result_interactions FROM anon;
REVOKE UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.result_interactions FROM authenticated;
GRANT SELECT, INSERT ON public.result_interactions TO authenticated;
GRANT ALL ON public.result_interactions TO service_role;
CREATE INDEX IF NOT EXISTS idx_result_interactions_user_created ON public.result_interactions (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_result_interactions_result_id ON public.result_interactions (search_result_id);

DROP POLICY IF EXISTS "Allow insert search_feedback" ON public.search_feedback;
DROP POLICY IF EXISTS "Allow select search_feedback" ON public.search_feedback;
CREATE POLICY "Search feedback owner or admin read" ON public.search_feedback FOR SELECT TO authenticated USING (user_id = (select auth.uid()) OR (select public.has_role((select auth.uid()), 'admin')));
CREATE POLICY "Search feedback owner insert" ON public.search_feedback FOR INSERT TO authenticated WITH CHECK (user_id = (select auth.uid()) AND EXISTS (SELECT 1 FROM public.searches s WHERE s.id = search_feedback.search_id AND s.user_id = (select auth.uid())));
REVOKE ALL ON public.search_feedback FROM anon;
REVOKE UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.search_feedback FROM authenticated;
GRANT SELECT, INSERT ON public.search_feedback TO authenticated;
GRANT ALL ON public.search_feedback TO service_role;
CREATE INDEX IF NOT EXISTS idx_search_feedback_user_created ON public.search_feedback (user_id, created_at DESC);

DROP POLICY IF EXISTS "Allow insert search_results" ON public.search_results;
DROP POLICY IF EXISTS "Allow select search_results" ON public.search_results;
CREATE POLICY "Approved search results public read" ON public.search_results FOR SELECT TO anon USING (EXISTS (SELECT 1 FROM public.searches s WHERE s.id = search_results.search_id AND s.display_approved = true));
CREATE POLICY "Search results approved or owner read" ON public.search_results FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.searches s WHERE s.id = search_results.search_id AND (s.display_approved = true OR s.user_id = (select auth.uid()))));
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.search_results FROM anon, authenticated;
GRANT SELECT ON public.search_results TO anon, authenticated;
GRANT ALL ON public.search_results TO service_role;