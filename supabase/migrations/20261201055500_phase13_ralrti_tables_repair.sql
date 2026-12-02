-- Fase 13: Reparación de tablas normativas de RALRTI (re-vinculación a estructura vigente, reactivación RIMPE ene-jun, completar RIMPE jul-dic y depurar duplicado de banano)

DO $$
DECLARE
  v_ralrti_id uuid := 'ef59e660-86dc-4d90-8389-67454c1dfbf8';
BEGIN
  UPDATE public.normative_tables
  SET
    is_active = false,
    updated_at = now()
  WHERE id = '60db4c7e-83fc-4428-bd6c-7e2175ae6a13'::uuid;

  UPDATE public.normative_tables
  SET
    is_active = true,
    effective_during = daterange(lower(effective_during), NULL, '[)'),
    updated_at = now()
  WHERE id = 'b855eecc-c26f-46e1-8d46-12a53234bb95'::uuid;

  UPDATE public.normative_tables
  SET
    rows_data = '[
      {"noveno_digito_ruc": 1, "fecha_maxima_vencimiento": "10 de enero"},
      {"noveno_digito_ruc": 2, "fecha_maxima_vencimiento": "12 de enero"},
      {"noveno_digito_ruc": 3, "fecha_maxima_vencimiento": "14 de enero"},
      {"noveno_digito_ruc": 4, "fecha_maxima_vencimiento": "16 de enero"},
      {"noveno_digito_ruc": 5, "fecha_maxima_vencimiento": "18 de enero"},
      {"noveno_digito_ruc": 6, "fecha_maxima_vencimiento": "20 de enero"},
      {"noveno_digito_ruc": 7, "fecha_maxima_vencimiento": "22 de enero"},
      {"noveno_digito_ruc": 8, "fecha_maxima_vencimiento": "24 de enero"},
      {"noveno_digito_ruc": 9, "fecha_maxima_vencimiento": "26 de enero"},
      {"noveno_digito_ruc": 0, "fecha_maxima_vencimiento": "28 de enero"}
    ]'::jsonb,
    markdown_content = E'| Noveno dígito del RUC | Fecha máxima de vencimiento |\n| --- | --- |\n| 1 | 10 de enero |\n| 2 | 12 de enero |\n| 3 | 14 de enero |\n| 4 | 16 de enero |\n| 5 | 18 de enero |\n| 6 | 20 de enero |\n| 7 | 22 de enero |\n| 8 | 24 de enero |\n| 9 | 26 de enero |\n| 0 | 28 de enero |',
    updated_at = now()
  WHERE id = 'a162df4a-3daf-4bce-ab1e-04eac0ec35aa'::uuid;

  WITH relink AS (
    SELECT nt.id AS table_id, curr.id AS new_struct_id, curr.norm_version_id AS new_version_id
    FROM public.normative_tables nt
    JOIN public.normative_structures ns_old ON ns_old.id = nt.structure_id
    JOIN LATERAL (
      SELECT ns_c.id, ns_c.norm_version_id
      FROM public.normative_structures ns_c
      JOIN public.norm_versions nv_c ON nv_c.id = ns_c.norm_version_id
      WHERE nv_c.norm_id = v_ralrti_id
        AND ns_c.is_current = true
        AND ns_c.structure_type = 'article'
        AND lower(btrim(ns_c.identifier)) = lower(btrim(
          COALESCE(
            NULLIF(nt.metadata->>'article_identifier', ''),
            split_part(ns_old.identifier, '::', 1)
          )
        ))
      LIMIT 1
    ) curr ON true
    WHERE nt.norm_id = v_ralrti_id
      AND nt.is_active = true
      AND ns_old.is_current = false
  )
  UPDATE public.normative_tables nt
  SET
    structure_id = r.new_struct_id,
    norm_version_id = r.new_version_id,
    updated_at = now()
  FROM relink r
  WHERE nt.id = r.table_id;
END $$;
