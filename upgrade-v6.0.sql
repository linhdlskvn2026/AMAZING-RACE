BEGIN;
CREATE TABLE IF NOT EXISTS public.race_direct_pin(event_id uuid PRIMARY KEY REFERENCES public.events(id), salt uuid NOT NULL, digest text NOT NULL);
CREATE TABLE IF NOT EXISTS public.race_pin_limit(run_id uuid PRIMARY KEY REFERENCES public.runs(id) ON DELETE CASCADE, failures int NOT NULL DEFAULT 0, locked_until timestamptz);
ALTER TABLE public.race_direct_pin ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.race_pin_limit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.race_direct_pin,public.race_pin_limit FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION public.race_set_pin(eid uuid,pin text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE salt_value uuid:=gen_random_uuid();
BEGIN
 IF NOT public.race_is_admin() OR NOT EXISTS(SELECT 1 FROM public.events WHERE id=eid AND owner=auth.uid()) THEN RAISE EXCEPTION 'Not allowed'; END IF;
 IF pin IS NULL OR pin !~ '^[0-9]{4}$' THEN RAISE EXCEPTION 'PIN must contain 4 digits'; END IF;
 INSERT INTO public.race_direct_pin VALUES(eid,salt_value,encode(sha256(convert_to(salt_value::text||pin,'UTF8')),'hex')) ON CONFLICT(event_id) DO UPDATE SET salt=excluded.salt,digest=excluded.digest;
 DELETE FROM public.race_pin_limit WHERE run_id IN (SELECT id FROM public.runs WHERE event_id=eid);
END $$;
CREATE OR REPLACE FUNCTION public.race_has_pin(eid uuid) RETURNS boolean LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$ SELECT public.race_is_admin() AND EXISTS(SELECT 1 FROM public.events e JOIN public.race_direct_pin p ON p.event_id=e.id WHERE e.id=eid AND e.owner=auth.uid()) $$;
CREATE OR REPLACE FUNCTION public.race_direct_grade(eid uuid,code text,pin text,points int,expected_pos int,retry boolean) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r public.runs; c jsonb; s jsonb; p public.race_direct_pin; lim public.race_pin_limit; st int;
BEGIN
 r:=public.get_run(eid,code);
 IF r.station_index IS DISTINCT FROM expected_pos OR NOT coalesce(r.pending,false) OR NOT coalesce(r.unlocked,false) OR NOT coalesce(r.welcomed,false) OR r.acknowledged<r.station_index THEN RETURN 'stale'; END IF;
 SELECT config INTO c FROM public.events WHERE id=eid AND status='published';
 st:=public.route_station(c,r.team_index,r.station_index); s:=c->'stations'->st;
 IF s IS NULL OR c IS NULL THEN RETURN 'stale'; END IF;
 IF retry IS NULL OR (NOT retry AND (points IS NULL OR points<0 OR points>coalesce((s->>'points')::int,0))) THEN RETURN 'points'; END IF;
 SELECT * INTO p FROM public.race_direct_pin WHERE event_id=eid; IF NOT FOUND THEN RETURN 'missing'; END IF;
 INSERT INTO public.race_pin_limit(run_id) VALUES(r.id) ON CONFLICT DO NOTHING;
 SELECT * INTO lim FROM public.race_pin_limit WHERE run_id=r.id FOR UPDATE;
 IF lim.locked_until>now() THEN RETURN 'locked'; END IF;
 IF pin IS NULL OR pin !~ '^[0-9]{4}$' OR p.digest<>encode(sha256(convert_to(p.salt::text||pin,'UTF8')),'hex') THEN
 UPDATE public.race_pin_limit SET failures=CASE WHEN lim.locked_until IS NOT NULL THEN 1 ELSE lim.failures+1 END,locked_until=CASE WHEN lim.locked_until IS NULL AND lim.failures>=4 THEN now()+interval '5 minutes' ELSE NULL END WHERE run_id=r.id;
 RETURN 'wrong'; END IF;
 DELETE FROM public.race_pin_limit WHERE run_id=r.id;
 IF retry THEN
 UPDATE public.runs SET pending=false,media=null WHERE id=r.id;
 INSERT INTO public.race_audit(event_id,run_id,station,actor,action) VALUES(eid,r.id,st,auth.uid(),'retry');
 ELSE
 UPDATE public.runs SET score=score+points,station_index=station_index+1,pending=false,unlocked=false,media=null WHERE id=r.id;
 INSERT INTO public.race_audit(event_id,run_id,station,actor,action,points) VALUES(eid,r.id,st,auth.uid(),'approve',points);
 END IF;
 RETURN 'ok';
END $$;
-- Only the program owner can use legacy admin approval; former referee accounts cannot.
CREATE OR REPLACE FUNCTION public.race_can_judge(eid uuid,st int) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$ SELECT EXISTS(SELECT 1 FROM public.events e WHERE e.id=eid AND e.owner=auth.uid() AND public.race_is_admin()) $$;
REVOKE ALL ON FUNCTION public.race_set_pin(uuid,text),public.race_has_pin(uuid),public.race_direct_grade(uuid,text,text,int,int,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.race_set_pin(uuid,text),public.race_has_pin(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.race_direct_grade(uuid,text,text,int,int,boolean) TO anon,authenticated;
-- Multiple accepted answers separated by |, never returned to the player.
CREATE OR REPLACE FUNCTION public.unlock_station(eid uuid,code text,guess text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r runs; a text;
BEGIN r:=get_run(eid,code); IF NOT r.welcomed OR r.acknowledged<r.station_index OR r.pending THEN RAISE EXCEPTION 'Continue first'; END IF;
SELECT config->'stations'->public.route_station(config,r.team_index,r.station_index)->>'answer' INTO a FROM events WHERE id=eid;
IF coalesce(trim(guess),'')='' OR NOT EXISTS(SELECT 1 FROM unnest(string_to_array(a,'|')) v WHERE trim(v)<>'' AND lower(regexp_replace(trim(v),'\s+','','g'))=lower(regexp_replace(trim(guess),'\s+','','g'))) THEN RAISE EXCEPTION 'Incorrect answer'; END IF;
UPDATE runs SET unlocked=true WHERE id=r.id; END $$;
-- Enforce evidence requirement and verify actual uploaded object and current station.
CREATE OR REPLACE FUNCTION public.submit_station(eid uuid,code text,media text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r runs; s jsonb; st int;
BEGIN r:=get_run(eid,code); IF NOT r.welcomed OR r.acknowledged<r.station_index THEN RAISE EXCEPTION 'Continue first'; END IF;
SELECT public.route_station(config,r.team_index,r.station_index) INTO st FROM events WHERE id=eid;
SELECT config->'stations'->st INTO s FROM events WHERE id=eid;
IF s IS NULL OR r.pending OR r.unlocked IS NOT TRUE THEN RAISE EXCEPTION 'Invalid submission'; END IF;
IF coalesce((s->>'requireEvidence')::boolean,false) AND media IS NULL THEN RAISE EXCEPTION 'Evidence required'; END IF;
IF media IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.media_log m JOIN storage.objects o ON o.name=m.path AND o.bucket_id='evidence' WHERE m.path=media AND m.run_id=r.id AND m.attempt_no=r.attempt_no AND m.station=st) THEN RAISE EXCEPTION 'Invalid media'; END IF;
UPDATE runs SET pending=true,media=submit_station.media WHERE id=r.id; END $$;
NOTIFY pgrst,'reload schema';
COMMIT;
