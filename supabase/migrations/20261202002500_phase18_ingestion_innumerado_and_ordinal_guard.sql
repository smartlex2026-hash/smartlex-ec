-- Fase 18: Trigger preventivo anti-colisión de innumerados y ordenamiento determinista de ordinal en normative_structures

UPDATE public.normative_structures ns
SET ordinal = 6702, updated_at = now()
FROM public.norm_versions nv
WHERE ns.norm_version_id = nv.id
  AND nv.norm_id = 'ef59e660-86dc-4d90-8389-67454c1dfbf8'
  AND ns.is_current = true
  AND ns.identifier = 'IV.2';

CREATE OR REPLACE FUNCTION public.guard_normative_structure_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_norm_id uuid;
  v_has_non_innum_base boolean := false;
  v_next_sub int4;
  v_base_num int4;
  v_sub_num int4;
BEGIN
  IF NEW.structure_type NOT IN ('article', 'other', 'transitory', 'reform', 'final') THEN
    RETURN NEW;
  END IF;

  IF NEW.structure_type = 'article'
     AND NEW.identifier ~ '^\d+$'
     AND COALESCE(NEW.content, '') ~* '^\s*[“"«'']?\s*Art(?:[íi]culo|\.)?\s*\(\.\.\.\)' THEN
    SELECT norm_id INTO v_norm_id
    FROM public.norm_versions
    WHERE id = NEW.norm_version_id;

    IF v_norm_id IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1
        FROM public.normative_structures ns
        JOIN public.norm_versions nv ON nv.id = ns.norm_version_id
        WHERE nv.norm_id = v_norm_id
          AND ns.structure_type = 'article'
          AND ns.identifier = NEW.identifier
          AND NOT COALESCE((ns.metadata->>'superseded_duplicate')::boolean, false)
          AND COALESCE(ns.content, '') !~* '^\s*[“"«'']?\s*Art(?:[íi]culo|\.)?\s*\(\.\.\.\)'
      ) INTO v_has_non_innum_base;

      IF v_has_non_innum_base THEN
        SELECT COALESCE(MAX((regexp_match(ns.identifier, '^\d+\.(\d+)$'))[1]::int4), 0) + 1
        INTO v_next_sub
        FROM public.normative_structures ns
        JOIN public.norm_versions nv ON nv.id = ns.norm_version_id
        WHERE nv.norm_id = v_norm_id
          AND ns.structure_type = 'article'
          AND ns.identifier ~ ('^' || NEW.identifier || '\.\d+$');

        NEW.identifier := NEW.identifier || '.' || v_next_sub::text;
        NEW.metadata := COALESCE(NEW.metadata, '{}'::jsonb) || jsonb_build_object(
          'is_innumerado', true,
          'after_article', regexp_replace(NEW.identifier, '\.\d+$', ''),
          'innumerado_order', v_next_sub
        );
      END IF;
    END IF;
  END IF;

  IF COALESCE(NEW.ordinal, 0) <= 1 AND COALESCE(NEW.identifier, '') <> '1' THEN
    IF NEW.identifier ~ '^\d+(?:\.\d+)?[A-Za-z]*$' THEN
      v_base_num := (regexp_match(NEW.identifier, '^(\d+)'))[1]::int4;
      v_sub_num := COALESCE(NULLIF((regexp_match(NEW.identifier, '^\d+\.(\d+)'))[1], '')::int4, 0);
      NEW.ordinal := (v_base_num * 100) + v_sub_num;
    ELSIF NEW.structure_type = 'other' OR NEW.identifier ~* '^DG' THEN
      NEW.ordinal := 900001;
    ELSIF NEW.structure_type = 'transitory' OR NEW.identifier ~* '^(DT|Transitoria|decima_)' THEN
      NEW.ordinal := 910001;
    ELSIF NEW.structure_type = 'reform' THEN
      NEW.ordinal := 920001;
    ELSIF NEW.structure_type = 'final' THEN
      NEW.ordinal := 930001;
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_guard_normative_structure_insert ON public.normative_structures;
CREATE TRIGGER trg_guard_normative_structure_insert
  BEFORE INSERT ON public.normative_structures
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_normative_structure_insert();
