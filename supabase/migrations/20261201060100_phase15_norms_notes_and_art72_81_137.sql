-- Fase 15: Registrar DE-1030 y Sentencia 17751-2021-00004, y restaurar contenido de Arts. 72, 81 y 137 en RALRTI

DO $$
DECLARE
  v_ralrti_id uuid := 'ef59e660-86dc-4d90-8389-67454c1dfbf8';
  v_de1030_id uuid;
  v_de1030_ver uuid;
  v_sent_id uuid;
  v_sent_ver uuid;
  v_sent_struct_id uuid;
  v_art75_id uuid;
  v_art72_curr uuid;
  v_art72_ver uuid;
  v_art81_curr uuid;
  v_art81_ver uuid;
BEGIN
  SELECT id INTO v_de1030_id FROM public.norms WHERE code = 'DE-1030' LIMIT 1;
  IF v_de1030_id IS NULL THEN
    INSERT INTO public.norms (
      code, name, short_name, normative_type, issuing_entity, publication_date, repository_status, metadata
    )
    VALUES (
      'DE-1030',
      'Decreto Ejecutivo No. 1030 — Ampliación del diferimiento de pago del Impuesto a la Renta e IVA para micro, pequeñas y medianas empresas (Suplemento del Registro Oficial No. 208 de 21 de mayo de 2020)',
      'DE 1030 (RO S 208)',
      'decree',
      'Presidencia de la República del Ecuador',
      '2020-05-21'::date,
      'loaded',
      jsonb_build_object('official_registry', 'Suplemento del Registro Oficial No. 208 de 21 de mayo de 2020')
    )
    RETURNING id INTO v_de1030_id;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.norm_versions WHERE norm_id = v_de1030_id) THEN
    INSERT INTO public.norm_versions (
      norm_id, version_number, title, published_on, effective_during, is_consolidated, status
    )
    VALUES (
      v_de1030_id, 1,
      'Decreto Ejecutivo No. 1030 (Suplemento del Registro Oficial No. 208 de 21 de mayo de 2020)',
      '2020-05-21'::date, daterange('2020-05-21'::date, NULL, '[)'), true, 'active'
    )
    RETURNING id INTO v_de1030_ver;

    INSERT INTO public.normative_structures (
      norm_version_id, structure_type, identifier, title, content, ordinal, review_status, is_current, legal_status, valid_from
    )
    VALUES (
      v_de1030_ver, 'article', '1',
      'Ampliación del diferimiento de pago previsto en el Decreto Ejecutivo No. 1021',
      'Amplía los beneficios de pago diferido de Impuesto a la Renta e IVA establecidos en el Decreto Ejecutivo No. 1021 a las pequeñas y medianas empresas de cualquier actividad económica, con excepción de las instituciones financieras.',
      1, 'approved', true, 'vigente', '2020-05-21'::date
    );
  END IF;

  SELECT id INTO v_sent_id FROM public.norms WHERE code = 'SENTENCIA-17751-2021-00004' LIMIT 1;
  IF v_sent_id IS NULL THEN
    INSERT INTO public.norms (
      code, name, short_name, normative_type, issuing_entity, publication_date, repository_status, metadata
    )
    VALUES (
      'SENTENCIA-17751-2021-00004',
      'Sentencia No. 17751-2021-00004 — Sala Especializada de lo Contencioso Tributario de la Corte Nacional de Justicia (Registro Oficial Edición Jurídica No. 40 de 22 de diciembre de 2022)',
      'Sentencia 17751-2021-00004',
      'other',
      'Corte Nacional de Justicia — Sala Especializada de lo Contencioso Tributario',
      '2022-12-22'::date,
      'loaded',
      jsonb_build_object('official_registry', 'Registro Oficial Edición Jurídica No. 40 de 22 de diciembre de 2022')
    )
    RETURNING id INTO v_sent_id;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.norm_versions WHERE norm_id = v_sent_id) THEN
    INSERT INTO public.norm_versions (
      norm_id, version_number, title, published_on, effective_during, is_consolidated, status
    )
    VALUES (
      v_sent_id, 1,
      'Sentencia No. 17751-2021-00004 (Registro Oficial Edición Jurídica No. 40 de 22 de diciembre de 2022)',
      '2022-12-22'::date, daterange('2022-12-22'::date, NULL, '[)'), true, 'active'
    )
    RETURNING id INTO v_sent_ver;

    INSERT INTO public.normative_structures (
      norm_version_id, structure_type, identifier, title, content, ordinal, review_status, is_current, legal_status, valid_from
    )
    VALUES (
      v_sent_ver, 'article', 'RESOLUCIÓN',
      'Anulación parcial del artículo innumerado quinto posterior al artículo 7 del RALRTI (Distribución de dividendos)',
      'Declara la ilegalidad y anulación del segundo párrafo del artículo innumerado quinto agregado a continuación del artículo 7 del Reglamento para la Aplicación de la Ley de Régimen Tributario Interno (incorporado por el Decreto Ejecutivo No. 1114), relativo a la presunción de distribución de dividendos por remesas de establecimientos permanentes.',
      1, 'approved', true, 'vigente', '2022-12-22'::date
    )
    RETURNING id INTO v_sent_struct_id;

    SELECT ns.id INTO v_art75_id
    FROM public.normative_structures ns
    JOIN public.norm_versions nv ON nv.id = ns.norm_version_id
    WHERE nv.norm_id = v_ralrti_id
      AND ns.is_current = true
      AND ns.structure_type = 'article'
      AND ns.identifier = '7.5'
    LIMIT 1;

    IF v_art75_id IS NOT NULL AND v_sent_struct_id IS NOT NULL THEN
      INSERT INTO public.structure_relations (
        source_structure_id, target_structure_id, relation_type, description, review_status
      )
      VALUES (
        v_art75_id, v_sent_struct_id, 'clarifies',
        'Sentencia No. 17751-2021-00004 (RO Edición Jurídica No. 40, 22-dic-2022) declaró la ilegalidad del segundo párrafo de este artículo sobre remesas de establecimientos permanentes.',
        'approved'
      )
      ON CONFLICT DO NOTHING;
    END IF;
  END IF;

  UPDATE public.normative_structures ns
  SET
    legal_status = 'derogado',
    content = '(Eliminado por el Decreto Ejecutivo No. 1114, Segundo Suplemento del Registro Oficial No. 260 de 4 de agosto de 2020).',
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND ns.identifier = '137'
    AND COALESCE(btrim(ns.content), '') = '';

  UPDATE public.normative_structures ns
  SET
    is_current = false,
    metadata = COALESCE(ns.metadata, '{}'::jsonb) || jsonb_build_object(
      'superseded_duplicate', true,
      'cleanup_note', 'Revertido registro vacío de v30 para restaurar contenido completo vigente de v26'
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.structure_type = 'article'
    AND ns.identifier IN ('72', '81')
    AND COALESCE(btrim(ns.content), '') = '';

  PERFORM public.recompute_article_timeline(v_ralrti_id, '72');
  PERFORM public.recompute_article_timeline(v_ralrti_id, '81');

  SELECT ns.id, ns.norm_version_id INTO v_art72_curr, v_art72_ver
  FROM public.normative_structures ns
  JOIN public.norm_versions nv ON nv.id = ns.norm_version_id
  WHERE nv.norm_id = v_ralrti_id AND ns.is_current = true AND ns.structure_type = 'article' AND ns.identifier = '72'
  LIMIT 1;

  IF v_art72_curr IS NOT NULL THEN
    UPDATE public.normative_structures
    SET title = 'Plazos para declarar y pagar', updated_at = now()
    WHERE id = v_art72_curr;

    UPDATE public.normative_tables
    SET structure_id = v_art72_curr, norm_version_id = v_art72_ver, updated_at = now()
    WHERE norm_id = v_ralrti_id AND code IN ('TBL_PLAZOS_IR_PN_SI', 'TBL_PLAZOS_IR_SOCIEDADES');
  END IF;

  SELECT ns.id, ns.norm_version_id INTO v_art81_curr, v_art81_ver
  FROM public.normative_structures ns
  JOIN public.norm_versions nv ON nv.id = ns.norm_version_id
  WHERE nv.norm_id = v_ralrti_id AND ns.is_current = true AND ns.structure_type = 'article' AND ns.identifier = '81'
  LIMIT 1;

  IF v_art81_curr IS NOT NULL THEN
    UPDATE public.normative_tables
    SET structure_id = v_art81_curr, norm_version_id = v_art81_ver, updated_at = now()
    WHERE norm_id = v_ralrti_id AND code = 'TBL_VENCIMIENTO_RUC_ESPECTACULOS';
  END IF;
END $$;
