BEGIN;
-- Preserve old shared clue images by copying them into missing language slots.
UPDATE public.events e SET config=jsonb_set(e.config,'{stations}',(
 SELECT coalesce(jsonb_agg(CASE WHEN s->'cipherImages'->>'shared' IS NOT NULL THEN
 jsonb_set(s,'{cipherImages}',jsonb_build_object('vi',s->'cipherImages'->'shared','en',s->'cipherImages'->'shared','zh',s->'cipherImages'->'shared') || ((s->'cipherImages')-'shared')) ELSE s END ORDER BY ord),'[]'::jsonb)
 FROM jsonb_array_elements(e.config->'stations') WITH ORDINALITY AS a(s,ord)
)) WHERE jsonb_typeof(e.config->'stations')='array' AND EXISTS(SELECT 1 FROM jsonb_array_elements(e.config->'stations') s WHERE s->'cipherImages'->>'shared' IS NOT NULL);
CREATE OR REPLACE FUNCTION public.race_submit_many(eid uuid,code text,paths text[],expected_pos int) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r public.runs; s jsonb; st int; n int;
BEGIN
 r:=public.get_run(eid,code);
 SELECT rr.* INTO r FROM public.runs rr WHERE rr.id=r.id FOR UPDATE;
 IF r.station_index IS DISTINCT FROM expected_pos OR NOT coalesce(r.welcomed,false) OR r.acknowledged<r.station_index OR coalesce(r.pending,false) OR r.unlocked IS NOT TRUE THEN RAISE EXCEPTION 'Invalid submission'; END IF;
 SELECT public.route_station(config,r.team_index,r.station_index),config->'stations'->public.route_station(config,r.team_index,r.station_index) INTO st,s FROM public.events WHERE id=eid AND status='published';
 IF s IS NULL THEN RAISE EXCEPTION 'Invalid station'; END IF;
 n:=coalesce(cardinality(paths),0);
 IF n>20 OR (coalesce((s->>'requireEvidence')::boolean,false) AND n=0) THEN RAISE EXCEPTION 'Evidence required or too many files'; END IF;
 IF n<>(SELECT count(DISTINCT p) FROM unnest(paths) p) OR EXISTS(SELECT 1 FROM unnest(paths) p WHERE NOT EXISTS(SELECT 1 FROM public.media_log m JOIN storage.objects o ON o.name=m.path AND o.bucket_id='evidence' WHERE m.path=p AND m.event_id=eid AND m.run_id=r.id AND m.attempt_no=r.attempt_no AND m.station=st)) THEN RAISE EXCEPTION 'Invalid media'; END IF;
 -- Keep first path for legacy compatibility; all files remain individually indexed in media_log.
 UPDATE public.runs SET pending=true,media=paths[1] WHERE id=r.id;
END $$;
REVOKE ALL ON FUNCTION public.race_submit_many(uuid,text,text[],int) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.race_submit_many(uuid,text,text[],int) TO anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
