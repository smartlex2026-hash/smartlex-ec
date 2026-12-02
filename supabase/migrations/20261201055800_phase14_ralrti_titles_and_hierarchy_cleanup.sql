-- Fase 14: Saneamiento de títulos, placeholders, títulos cruzados, nodos mal clasificados y artículos derogados en RALRTI

DO $$
DECLARE
  v_ralrti_id uuid := 'ef59e660-86dc-4d90-8389-67454c1dfbf8';
BEGIN
  UPDATE public.normative_structures ns
  SET
    title = CASE ns.identifier
      WHEN '22' THEN 'Prestaciones sociales'
      WHEN '19' THEN 'Ingresos de instituciones de carácter privado sin fines de lucro'
      WHEN '26' THEN 'No deducibilidad de operaciones con empresas inexistentes o fantasmas'
      WHEN '27' THEN 'Límites de gastos deducibles'
      WHEN '30' THEN 'Obtención del seguro de salud'
      WHEN '31' THEN 'Certificación de los Auditores Independientes'
      WHEN '50' THEN 'Base imponible para personas con discapacidad o sustitutos'
      WHEN '200' THEN 'Cálculo del ICE vehículos motorizados de transporte terrestre'
      WHEN '237' THEN 'De las sanciones'
      WHEN '148' THEN 'Momento de la retención de IVA'
      WHEN '158' THEN 'Declaración del impuesto'
      WHEN '51A' THEN 'Excepción a la reducción de tarifa de impuesto a la renta'
      WHEN '77.1' THEN 'Intereses por el anticipo pagado'
      WHEN '140.1' THEN 'Tarifa del cinco por ciento (5%) del IVA para materiales de construcción'
      WHEN '253' THEN 'Contratos de prestación de servicios específicos con riesgo'
      WHEN '253.2' THEN 'Reglas de retención en la fuente'
      WHEN '253.22' THEN 'Excepción de retención en actividades agropecuarias'
      WHEN 'decima_segunda' THEN 'Disposición Transitoria Décimo Segunda'
      ELSE ns.title
    END,
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND ns.identifier IN (
      '22', '19', '26', '27', '30', '31', '50', '200', '237',
      '148', '158', '51A', '77.1', '140.1', '253', '253.2', '253.22', 'decima_segunda'
    );

  UPDATE public.normative_structures ns
  SET
    structure_type = 'chapter',
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND ns.identifier IN ('Capítulo II', '12.1', '139');

  UPDATE public.normative_structures ns
  SET
    title = COALESCE(
      public.extract_clean_article_epigraph(ns.title, ns.content),
      NULLIF(btrim(regexp_replace(ns.title, '^\s*(?:Art(?:[íi]culo|\.)?\s*(?:\(\.\.\.\)|[\d.]+|[A-Za-z0-9.-]+)\s*[:.-]*\s*)+', '', 'i')), '')
    ),
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND (
      ns.title ~* '^(art\.?|artículo)\s*'
      OR length(ns.title) > 140
      OR ns.title IS NULL
      OR btrim(ns.title) = ''
    )
    AND public.extract_clean_article_epigraph(ns.title, ns.content) IS DISTINCT FROM ns.title;

  UPDATE public.normative_structures ns
  SET
    legal_status = 'derogado',
    updated_at = now()
  FROM public.norm_versions nv
  WHERE ns.norm_version_id = nv.id
    AND nv.norm_id = v_ralrti_id
    AND ns.is_current = true
    AND ns.structure_type = 'article'
    AND COALESCE(btrim(ns.content), '') = ''
    AND ns.identifier IN ('76', '78', '80', '86.1', '125.1', '141.1', '232.1', '233', '279.7', 'DT.1', 'DT.6', 'DT.21');
END $$;
