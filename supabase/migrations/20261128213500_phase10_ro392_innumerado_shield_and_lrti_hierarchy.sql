-- =============================================================================
-- MIGRACIÓN FASE 10: ESCUDO ANTI-COLISIÓN DE ARTÍCULOS INNUMERADOS EN
-- OPERACIONES_REFORMA (R.O. 9S 392) Y JERARQUÍA DE LEY ORDINARIA PARA LRTI
-- (Sentencia No. 010-18-SIN-CC / Resolución No. 10 Corte Constitucional, R.O.S. 57 de 24-jul-2018)
-- =============================================================================

-- 1. Actualizar jerarquía normativa de LRTI y leyes reformatorias a 'law' (Ley ordinaria)
UPDATE public.norms
SET normative_type = 'law',
    metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object(
      'hierarchy_note', 'Mediante Resolución de la Corte Constitucional No. 10 (Sentencia No. 010-18-SIN-CC), publicada en R.O. Suplemento 57 de 24 de julio de 2018, se declaró la inconstitucionalidad por el fondo de la frase "que tiene la jerarquía de Orgánica" agregada por el artículo 153 de la Ley Reformatoria para la Equidad Tributaria del Ecuador.'
    )
WHERE code IN ('LRTI', 'LEY-2007-242', 'LEY-2009-94', 'LEY-2016-913-NOTARIAL');

-- 2. Mejorar parse_article_subelements para separar párrafos con salto de línea simple
CREATE OR REPLACE FUNCTION public.parse_article_subelements(p_article_identifier text, p_content text)
 RETURNS TABLE(sub_identifier text, sub_kind text, sub_code text, display_marker text, ordinal integer, content text)
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
DECLARE
  v_clean text := trim(regexp_replace(COALESCE(p_content, ''), E'\\r\\n?', E'\n', 'g'));
  v_lines text[];
  v_line text;
  v_trimmed text;
  v_curr_kind text := null;
  v_curr_code text := null;
  v_curr_marker text := null;
  v_curr_buf text := '';
  v_ord integer := 0;
  v_p_count integer := 0;
  v_m text[];
  v_has_markers boolean := false;
  v_blocks text[];
  v_b text;
BEGIN
  IF v_clean = '' THEN
    RETURN;
  END IF;

  v_lines := string_to_array(v_clean, E'\n');

  FOREACH v_line IN ARRAY v_lines LOOP
    v_trimmed := trim(v_line);
    IF v_trimmed ~* '^(?:\*\*)?[a-zñ]\)(?:\*\*)?\s+\S'
       OR v_trimmed ~* '^(?:\*\*)?(?:\d{1,2}|[IVX]{1,4})(?:\.\-|\.|\))(?:\*\*)?\s+\S' THEN
      v_has_markers := true;
      EXIT;
    END IF;
  END LOOP;

  IF NOT v_has_markers THEN
    IF v_clean ~ E'\n\\s*\n' THEN
      v_blocks := regexp_split_to_array(v_clean, E'\n\\s*\n+');
    ELSE
      v_blocks := regexp_split_to_array(v_clean, E'\n+');
    END IF;
    FOREACH v_b IN ARRAY v_blocks LOOP
      v_b := trim(v_b);
      IF v_b <> '' THEN
        v_ord := v_ord + 1;
        sub_identifier := p_article_identifier || '::p:' || v_ord::text;
        sub_kind := 'paragraph';
        sub_code := v_ord::text;
        display_marker := 'Inciso ' || v_ord::text;
        ordinal := v_ord;
        content := v_b;
        RETURN NEXT;
      END IF;
    END LOOP;
    RETURN;
  END IF;

  FOREACH v_line IN ARRAY v_lines LOOP
    v_trimmed := trim(v_line);
    IF v_trimmed = '' THEN
      IF v_curr_buf <> '' THEN
        v_curr_buf := v_curr_buf || E'\n';
      END IF;
      CONTINUE;
    END IF;

    IF v_trimmed ~* '^(?:\*\*)?([a-zñ])\)(?:\*\*)?\s+(.+)$' THEN
      IF trim(v_curr_buf) <> '' THEN
        v_ord := v_ord + 1;
        IF v_curr_kind IS NULL THEN
          v_p_count := v_p_count + 1;
          sub_identifier := p_article_identifier || '::p:' || v_p_count::text;
          sub_kind := 'paragraph';
          sub_code := v_p_count::text;
          display_marker := 'Inciso ' || v_p_count::text;
        ELSE
          sub_identifier := p_article_identifier || '::' || CASE WHEN v_curr_kind = 'literal' THEN 'lit:' WHEN v_curr_kind = 'numeral' THEN 'num:' ELSE 'p:' END || v_curr_code;
          sub_kind := v_curr_kind;
          sub_code := v_curr_code;
          display_marker := v_curr_marker;
        END IF;
        ordinal := v_ord;
        content := trim(v_curr_buf);
        RETURN NEXT;
      END IF;

      v_m := regexp_match(v_trimmed, '^(?:\*\*)?([a-zñA-ZÑ])\)(?:\*\*)?\s+(.+)$');
      v_curr_kind := 'literal';
      v_curr_code := lower(v_m[1]);
      v_curr_marker := lower(v_m[1]) || ')';
      v_curr_buf := v_trimmed;

    ELSIF v_trimmed ~ '^(?:\*\*)?(\d{1,2})(?:\.\-|\.|\))(?:\*\*)?\s+(.+)$' THEN
      IF trim(v_curr_buf) <> '' THEN
        v_ord := v_ord + 1;
        IF v_curr_kind IS NULL THEN
          v_p_count := v_p_count + 1;
          sub_identifier := p_article_identifier || '::p:' || v_p_count::text;
          sub_kind := 'paragraph';
          sub_code := v_p_count::text;
          display_marker := 'Inciso ' || v_p_count::text;
        ELSE
          sub_identifier := p_article_identifier || '::' || CASE WHEN v_curr_kind = 'literal' THEN 'lit:' WHEN v_curr_kind = 'numeral' THEN 'num:' ELSE 'p:' END || v_curr_code;
          sub_kind := v_curr_kind;
          sub_code := v_curr_code;
          display_marker := v_curr_marker;
        END IF;
        ordinal := v_ord;
        content := trim(v_curr_buf);
        RETURN NEXT;
      END IF;

      v_m := regexp_match(v_trimmed, '^(?:\*\*)?(\d{1,2})(?:\.\-|\.|\))(?:\*\*)?\s+(.+)$');
      v_curr_kind := 'numeral';
      v_curr_code := v_m[1];
      v_curr_marker := v_m[1] || '.';
      v_curr_buf := v_trimmed;

    ELSE
      IF v_curr_buf = '' THEN
        v_curr_buf := v_trimmed;
      ELSE
        v_curr_buf := v_curr_buf || E'\n' || v_trimmed;
      END IF;
    END IF;
  END LOOP;

  IF trim(v_curr_buf) <> '' THEN
    v_ord := v_ord + 1;
    IF v_curr_kind IS NULL THEN
      v_p_count := v_p_count + 1;
      sub_identifier := p_article_identifier || '::p:' || v_p_count::text;
      sub_kind := 'paragraph';
      sub_code := v_p_count::text;
      display_marker := 'Inciso ' || v_p_count::text;
    ELSE
      sub_identifier := p_article_identifier || '::' || CASE WHEN v_curr_kind = 'literal' THEN 'lit:' WHEN v_curr_kind = 'numeral' THEN 'num:' ELSE 'p:' END || v_curr_code;
      sub_kind := v_curr_kind;
      sub_code := v_curr_code;
      display_marker := v_curr_marker;
    END IF;
    ordinal := v_ord;
    content := trim(v_curr_buf);
    RETURN NEXT;
  END IF;
END;
$function$;
