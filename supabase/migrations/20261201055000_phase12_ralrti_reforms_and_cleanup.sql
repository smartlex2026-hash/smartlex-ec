-- Fase 12: Aplicar reformas pendientes (DE-929, DE-869, DE-157), revertir contaminación COPCI de DE-586 y reordenar versiones de RALRTI

DO $$
DECLARE
  v_ralrti_id uuid := 'ef59e660-86dc-4d90-8389-67454c1dfbf8';
  v_art text;
  v_dt14_id uuid := '59ffa0e4-a989-49fe-86be-6f30169bb185';
BEGIN
  -- 1. Aplicar DE-929 (2S RO No. 444, 2023-11-24): Derogatoria de artículos del IRBP (Botellas Plásticas) en RALRTI
  FOREACH v_art IN ARRAY ARRAY['9.1', '9.2', '9.3', '173.2'] LOOP
    PERFORM public.apply_official_registry_reform(
      p_target_norm_code := 'RALRTI'::text,
      p_target_article_identifier := v_art::text,
      p_new_title := NULL::text,
      p_new_content := '(Derogado por la Disposición Derogatoria del Decreto Ejecutivo No. 929, publicado en el Segundo Suplemento del Registro Oficial No. 444 de 24 de noviembre de 2023).'::text,
      p_effective_date := '2023-11-24'::date,
      p_valid_until := NULL::date,
      p_change_type := 'repealed'::text,
      p_reform_source_cite := 'Decreto Ejecutivo No. 929 — Expídese el Reglamento General al Decreto Ley de Urgencia Económica de Creación del Impuesto Redimible a las Botellas Plásticas no Retornables (Segundo Suplemento del Registro Oficial No. 444 de 24 de noviembre de 2023)'::text,
      p_official_registry_cite := 'Segundo Suplemento del Registro Oficial No. 444 de 24 de noviembre de 2023'::text,
      p_summary_change := 'Derogación del Capítulo II "Impuesto Redimible a las Botellas Plásticas No Retornables" del Título innumerado denominado "Impuestos Ambientales".'::text,
      p_modifying_structure_id := NULL::uuid,
      p_source_document_id := 'e4ebd956-b018-4323-b10e-2e2c567ba193'::uuid,
      p_legal_status := 'derogado'::text,
      p_normative_tables := NULL::jsonb,
      p_operations := NULL::jsonb
    );
  END LOOP;

  -- 2. Registrar DE-869 (2S RO No. 660, 2015-12-31) y derogar Disposición Transitoria Décima Cuarta
  INSERT INTO public.norm_versions (
    norm_id, version_number, title, source_document_id, published_on,
    effective_during, is_consolidated, status, metadata
  )
  SELECT
    v_ralrti_id,
    (SELECT COALESCE(MAX(version_number), 0) + 1 FROM public.norm_versions WHERE norm_id = v_ralrti_id),
    'Decreto Ejecutivo No. 869 — Reforma al Reglamento para la aplicación de la Ley de Régimen Tributario Interno (Segundo Suplemento del Registro Oficial No. 660 de 31 de diciembre de 2015)',
    'cc7e4d80-ff5d-4b06-ab1e-865f3991fe8d'::uuid,
    '2015-12-31'::date,
    daterange('2016-01-01'::date, NULL, '[)'),
    true,
    'active',
    jsonb_build_object(
      'official_registry', 'Segundo Suplemento del Registro Oficial No. 660 de 31 de diciembre de 2015',
      'summary_change', 'Regulaciones del impuesto a la renta único para el sector bananero y derogatoria de la Disposición Transitoria Décima Cuarta.'
    )
  WHERE NOT EXISTS (
    SELECT 1 FROM public.norm_versions
    WHERE norm_id = v_ralrti_id
      AND (source_document_id = 'cc7e4d80-ff5d-4b06-ab1e-865f3991fe8d'::uuid OR title ILIKE '%Decreto Ejecutivo No. 869%')
  );

  IF EXISTS (SELECT 1 FROM public.normative_structures WHERE id = v_dt14_id) THEN
    UPDATE public.normative_structures
    SET
      legal_status = 'derogado',
      content = CASE WHEN COALESCE(btrim(content), '') = '' THEN '(Derogada por la Disposición Derogatoria Única del Decreto Ejecutivo No. 869, R.O. 2S 660 de 31 de diciembre de 2015).' ELSE content END,
      valid_until = COALESCE(valid_until, '2016-01-01'::date),
      updated_at = now()
    WHERE id = v_dt14_id;
  END IF;

  -- 3. Registrar DE-157 (3S RO No. 496, 2024-02-09) en norm_versions de RALRTI si no existe
  INSERT INTO public.norm_versions (
    norm_id, version_number, title, source_document_id, published_on,
    effective_during, is_consolidated, status, metadata
  )
  SELECT
    v_ralrti_id,
    (SELECT COALESCE(MAX(version_number), 0) + 1 FROM public.norm_versions WHERE norm_id = v_ralrti_id),
    'Decreto Ejecutivo No. 157 — Reglamento General de la Ley de Eficiencia Económica y Generación de Empleo (Tercer Suplemento del Registro Oficial No. 496 de 9 de febrero de 2024)',
    '17274cd9-7cbb-46da-8a73-ed606d078fcb'::uuid,
    '2024-02-09'::date,
    daterange('2024-03-01'::date, NULL, '[)'),
    true,
    'active',
    jsonb_build_object(
      'official_registry', 'Tercer Suplemento del Registro Oficial No. 496 de 9 de febrero de 2024',
      'summary_change', 'Disposición Reformatoria Sexta: reformas al RALRTI en residencia fiscal, deducciones adicionales, retenciones y devolución de IVA.'
    )
  WHERE NOT EXISTS (
    SELECT 1 FROM public.norm_versions
    WHERE norm_id = v_ralrti_id
      AND (source_document_id = '17274cd9-7cbb-46da-8a73-ed606d078fcb'::uuid OR title ILIKE '%Decreto Ejecutivo No. 157%')
  );

  -- 4. Revertir contaminación COPCI en DE-586 (v31) y registros vacíos erróneos de v31/v41
  UPDATE public.normative_structures ns
  SET
    is_current = false,
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'superseded_duplicate', true,
      'cleanup_note', 'Revertido: registro contaminado con artículo de COPCI o contenido vacío'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.structure_type = 'article'
    AND (
      (nv.version_number = 31 AND ns.identifier IN (
        '33', '45', '53', '195', '235', '241', '244', '245', '249', '252', '255', '259',
        '181.2', '199.5', '240.1', '265'
      ))
      OR (nv.version_number = 41 AND ns.identifier = '192' AND COALESCE(btrim(ns.content), '') = '')
    );

  FOREACH v_art IN ARRAY ARRAY[
    '33', '45', '53', '195', '235', '241', '244', '245', '249', '252', '255', '259',
    '181.2', '199.5', '240.1', '265', '192'
  ] LOOP
    PERFORM public.recompute_article_timeline(v_ralrti_id, v_art);
  END LOOP;

  -- 5. Reordenar cronológicamente version_number en RALRTI
  WITH ordered AS (
    SELECT id, row_number() OVER (ORDER BY published_on ASC NULLS LAST, created_at ASC, id ASC) AS new_ver
    FROM public.norm_versions
    WHERE norm_id = v_ralrti_id
  )
  UPDATE public.norm_versions nv
  SET version_number = o.new_ver + 10000
  FROM ordered o
  WHERE nv.id = o.id;

  UPDATE public.norm_versions
  SET version_number = version_number - 10000
  WHERE norm_id = v_ralrti_id
    AND version_number > 10000;
END $$;
