-- Fase 17: Restaurar Art. 7 de RALRTI, limpiar 7.2 duplicado, corregir parent_title/ordinal en leyes y reglamentos, y blindar ingesta

DO $$
DECLARE
  v_ralrti_id uuid := 'ef59e660-86dc-4d90-8389-67454c1dfbf8';
BEGIN
  UPDATE public.normative_structures ns
  SET
    is_current = false,
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'superseded_duplicate', true,
      'cleanup_note', 'Revertido: artículo innumerado Art. (...) guardado por error sobre el Art. 7 base'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.structure_type = 'article'
    AND ns.identifier = '7'
    AND nv.version_number > 1
    AND ns.content ~* '^\s*[“"«'']?\s*Art(?:[íi]culo|\.)?\s*\(\.\.\.\)';

  PERFORM public.recompute_article_timeline(v_ralrti_id, '7');

  UPDATE public.normative_structures ns
  SET
    title = 'Domicilio o residencia habitual de Personas Naturales',
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'parent_title', 'Título I: DEL IMPUESTO A LA RENTA',
      'parent_chapter', 'Capítulo I: NORMAS GENERALES'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND ns.identifier = '7';

  UPDATE public.normative_structures ns
  SET
    is_current = false,
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'superseded_duplicate', true,
      'cleanup_note', 'Duplicado de 7.5 (Distribución de dividendos)'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.structure_type = 'article'
    AND ns.identifier = '7.2';

  UPDATE public.normative_structures ns
  SET structure_type = 'chapter', updated_at = now()
  FROM public.norm_versions nv
  JOIN public.norms n ON n.id = nv.norm_id
  WHERE ns.norm_version_id = nv.id
    AND n.code = 'CT'
    AND ns.structure_type = 'article'
    AND ns.identifier ~* '^Cap[íi]tulo\s+';

  UPDATE public.normative_structures ns
  SET
    structure_type = 'other',
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'parent_title', 'DISPOSICIONES GENERALES',
      'parent_chapter', NULL
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.identifier IN ('DG', 'DG-3', 'DG.3.1', 'DG_14', 'Disposiciones Generales');

  UPDATE public.normative_structures ns
  SET
    structure_type = 'transitory',
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'parent_title', 'DISPOSICIONES TRANSITORIAS Y FINALES',
      'parent_chapter', NULL
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.identifier IN ('DT.1', 'DT.6', 'DT.21', 'DT_29', 'DT_30', 'decima_segunda', 'Transitoria Décima Cuarta', 'transitory');

  UPDATE public.normative_structures ns
  SET
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'parent_title', 'Título V-A: RÉGIMEN ESPECIAL DEL IMPUESTO A LA RENTA ÚNICO A LOS OPERADORES DE PRONÓSTICOS DEPORTIVOS',
      'parent_chapter', 'Capítulo I: DISPOSICIONES GENERALES'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.identifier IN ('V.A.1', 'V.A.2', 'Innumerado');

  UPDATE public.normative_structures ns
  SET
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'parent_title', 'Título V: RÉGIMEN TRIBUTARIO DE LAS EMPRESAS PETROLERAS',
      'parent_chapter', 'Capítulo IV: CONTRATOS DE PRESTACIÓN DE SERVICIOS ESPECÍFICOS CON RIESGO'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.identifier = '253.2';

  UPDATE public.normative_structures ns
  SET
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'parent_title', CASE
        WHEN ns.identifier LIKE '97.%' THEN 'TÍTULO CUARTO: DEL RÉGIMEN IMPOSITIVO SIMPLIFICADO (RISE)'
        WHEN (regexp_match(ns.identifier, '^(\d+)'))[1]::int4 BETWEEN 1 AND 51 THEN 'TÍTULO PRIMERO: IMPUESTO A LA RENTA'
        WHEN (regexp_match(ns.identifier, '^(\d+)'))[1]::int4 BETWEEN 52 AND 74 THEN 'TÍTULO SEGUNDO: IMPUESTO AL VALOR AGREGADO'
        WHEN (regexp_match(ns.identifier, '^(\d+)'))[1]::int4 BETWEEN 75 AND 88 THEN 'TÍTULO TERCERO: IMPUESTO A LOS CONSUMOS ESPECIALES'
        ELSE 'TÍTULO QUINTO: DISPOSICIONES GENERALES'
      END
    ),
    updated_at = now()
  FROM public.norm_versions nv
  JOIN public.norms n ON n.id = nv.norm_id
  WHERE ns.norm_version_id = nv.id
    AND n.code = 'LRTI'
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND (ns.metadata->>'parent_title' IS NULL OR btrim(ns.metadata->>'parent_title') = '')
    AND ns.identifier ~ '^\d+';

  UPDATE public.normative_structures ns
  SET
    ordinal = CASE
      WHEN ns.identifier ~ '^\d+(?:\.\d+)?[A-Za-z]*$' THEN
        ((regexp_match(ns.identifier, '^(\d+)'))[1]::int4 * 100)
        + COALESCE(NULLIF((regexp_match(ns.identifier, '^\d+\.(\d+)'))[1], '')::int4, 0)
      WHEN ns.structure_type = 'other' OR ns.identifier ~* '^DG' THEN 900000 + LEAST(GREATEST(COALESCE(ns.ordinal, 1), 1), 999)
      WHEN ns.structure_type = 'transitory' OR ns.identifier ~* '^(DT|Transitoria|decima_)' THEN 910000 + LEAST(GREATEST(COALESCE(ns.ordinal, 1), 1), 999)
      WHEN ns.structure_type = 'reform' THEN 920000 + LEAST(GREATEST(COALESCE(ns.ordinal, 1), 1), 999)
      WHEN ns.structure_type = 'final' THEN 930000 + LEAST(GREATEST(COALESCE(ns.ordinal, 1), 1), 999)
      WHEN ns.identifier ~* '^V\.A\.(\d+)' THEN 25400 + ((regexp_match(ns.identifier, '^V\.A\.(\d+)'))[1]::int4 * 10)
      WHEN ns.identifier = 'Innumerado' THEN 25490
      ELSE COALESCE(NULLIF(ns.ordinal, 1), 890000)
    END,
    updated_at = now()
  FROM public.norm_versions nv
  JOIN public.norms n ON n.id = nv.norm_id
  WHERE ns.norm_version_id = nv.id
    AND n.normative_type IN ('law', 'organic_law', 'regulation')
    AND ns.is_current = true
    AND ns.structure_type NOT IN ('title', 'chapter', 'literal', 'numeral', 'paragraph', 'item');
END $$;
