-- Fase 16: Candado atómico anti-duplicados para la ingesta de PDFs en n8n (protección de créditos Gemini)

CREATE OR REPLACE FUNCTION public.acquire_document_ingestion_lock(
  p_storage_path text DEFAULT NULL,
  p_google_drive_file_id text DEFAULT NULL,
  p_file_name text DEFAULT NULL,
  p_force_reingest boolean DEFAULT false,
  p_lock_minutes integer DEFAULT 30
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_clean_path text := NULLIF(btrim(COALESCE(p_storage_path, '')), '');
  v_clean_gdrive text := NULLIF(btrim(COALESCE(p_google_drive_file_id, '')), '');
  v_clean_name text := COALESCE(NULLIF(btrim(COALESCE(p_file_name, '')), ''), 'documento.pdf');
  v_lock_key text;
  v_doc record;
  v_new_id uuid;
BEGIN
  v_lock_key := COALESCE(v_clean_gdrive, v_clean_path, v_clean_name);
  PERFORM pg_advisory_xact_lock(hashtext('smartlex_doc_lock:' || v_lock_key));

  SELECT id, status, updated_at, file_name
  INTO v_doc
  FROM public.documents
  WHERE (v_clean_gdrive IS NOT NULL AND google_drive_file_id = v_clean_gdrive)
     OR (v_clean_path IS NOT NULL AND storage_path = v_clean_path)
  ORDER BY updated_at DESC
  LIMIT 1
  FOR UPDATE;

  IF v_doc.id IS NOT NULL THEN
    IF v_doc.status = 'processing' AND v_doc.updated_at > now() - make_interval(mins => GREATEST(COALESCE(p_lock_minutes, 30), 1)) THEN
      RETURN jsonb_build_object(
        'acquired', false,
        'skip', true,
        'reason', 'already_processing',
        'document_id', v_doc.id,
        'status', v_doc.status
      );
    END IF;

    IF v_doc.status = 'processed' AND NOT COALESCE(p_force_reingest, false) THEN
      RETURN jsonb_build_object(
        'acquired', false,
        'skip', true,
        'reason', 'already_processed',
        'document_id', v_doc.id,
        'status', v_doc.status
      );
    END IF;

    UPDATE public.documents
    SET
      status = 'processing',
      updated_at = now()
    WHERE id = v_doc.id;

    RETURN jsonb_build_object(
      'acquired', true,
      'skip', false,
      'reason', 'lock_acquired',
      'document_id', v_doc.id,
      'status', 'processing'
    );
  END IF;

  INSERT INTO public.documents (
    file_name, mime_type, storage_bucket, storage_path, google_drive_file_id, status
  )
  VALUES (
    v_clean_name, 'application/pdf', 'legal-documents', v_clean_path, v_clean_gdrive, 'processing'
  )
  RETURNING id INTO v_new_id;

  RETURN jsonb_build_object(
    'acquired', true,
    'skip', false,
    'reason', 'created_and_locked',
    'document_id', v_new_id,
    'status', 'processing'
  );
END;
$function$;
