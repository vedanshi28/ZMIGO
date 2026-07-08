CLASS zcl_http_mat_characteristics DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.

    TYPES: BEGIN OF ty_req,
             Material TYPE c LENGTH 18,
             Batch    TYPE I_Batch-Batch,
           END OF ty_req.

    TYPES: tt_req TYPE STANDARD TABLE OF ty_req WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_char,
             Material         TYPE c LENGTH 18,
             Batch            TYPE I_Batch-Batch,
             CharcInternalID  TYPE string,
             Characteristic   TYPE string,
             CharcDescription TYPE string,
             CharcValue       TYPE string,
           END OF ty_char.

    TYPES: tt_char TYPE STANDARD TABLE OF ty_char WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_res,
             IsSuccess            TYPE string,
             ErrorMessage         TYPE string,
             BatchClassifications TYPE tt_char,
           END OF ty_res.

    INTERFACES if_http_service_extension.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_HTTP_MAT_CHARACTERISTICS IMPLEMENTATION.


  METHOD if_http_service_extension~handle_request.
    CASE request->get_method( ).
      WHEN CONV string( if_web_http_client=>post ).

        DATA: lv_res TYPE ty_res,
              lt_req TYPE tt_req,
              ls_req TYPE ty_req.

        DATA(lv_body) = request->get_text( ).
        /ui2/cl_json=>deserialize(
          EXPORTING json = lv_body
          CHANGING  data = lt_req
        ).

        TRY.
            LOOP AT lt_req INTO ls_req.
              ls_req-Material = |{ ls_req-Material ALPHA = IN }|.
*              SELECT DISTINCT
*                a~Material,
*                a~CharcInternalID,
*                b~Characteristic,
*                c~CharcDescription,
*                CASE b~CharcDataType
*                  WHEN 'NUM'  THEN CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
*                  WHEN 'CHAR' THEN CAST( v~CharcValue            AS CHAR( 50 ) )
*                  WHEN 'DATE' THEN CAST( v~CharcFromDate         AS CHAR( 50 ) )
*                  WHEN 'TIME' THEN CAST( v~CharcFromTime         AS CHAR( 50 ) )
*                  ELSE             CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
*                END AS CharcValue
*              FROM I_BatchCharacteristicTP_2 AS a
*              LEFT JOIN I_BatchCharacteristicValueTP_2 AS v
*                ON  a~Material       = v~Material
*                AND a~Batch          = v~Batch
*                AND a~CharcInternalID = v~CharcInternalID
*              LEFT JOIN I_ClfnCharacteristic AS b
*                ON a~CharcInternalID = b~CharcInternalID
*              LEFT OUTER JOIN I_ClfnCharcDescForKeyDate(
*                P_KeyDate = @( cl_abap_context_info=>get_system_date( ) )
*              ) AS c
*                ON  a~CharcInternalID = c~CharcInternalID
*                AND c~Language        = @sy-langu
*              WHERE a~Material = @ls_req-Material
*              ORDER BY a~Material, a~CharcInternalID
*              APPENDING CORRESPONDING FIELDS OF TABLE @lv_res-BatchClassifications.

              " In fetchDetails method - change WHERE clause to accept optional batch
              SELECT DISTINCT
                a~Material,
                a~Batch,
                a~CharcInternalID,
                b~Characteristic,
                c~CharcDescription,
                CASE b~CharcDataType
                  WHEN 'NUM'  THEN CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
                  WHEN 'CHAR' THEN CAST( v~CharcValue            AS CHAR( 50 ) )
                  WHEN 'DATE' THEN CAST( v~CharcFromDate         AS CHAR( 50 ) )
                  WHEN 'TIME' THEN CAST( v~CharcFromTime         AS CHAR( 50 ) )
                  ELSE             CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
                END AS CharcValue
              FROM I_BatchCharacteristicTP_2 AS a
              LEFT JOIN I_BatchCharacteristicValueTP_2 AS v
                ON  a~Material        = v~Material
                AND a~Batch           = v~Batch
                AND a~CharcInternalID = v~CharcInternalID
              LEFT JOIN I_ClfnCharacteristic AS b
                ON a~CharcInternalID = b~CharcInternalID
              LEFT OUTER JOIN I_ClfnCharcDescForKeyDate(
                P_KeyDate = @( cl_abap_context_info=>get_system_date( ) )
              ) AS c
                ON  a~CharcInternalID = c~CharcInternalID
                AND c~Language        = @sy-langu
              WHERE a~Material = @ls_req-Material
                AND ( @ls_req-Batch = '' OR a~Batch = @ls_req-Batch )
              ORDER BY a~Material, a~Batch, a~CharcInternalID
              APPENDING CORRESPONDING FIELDS OF TABLE @lv_res-BatchClassifications.

            ENDLOOP.

            " Strip leading zeros from Material in results
            LOOP AT lv_res-BatchClassifications ASSIGNING FIELD-SYMBOL(<fs_char>).
              <fs_char>-Material = |{ <fs_char>-Material ALPHA = OUT }|.
              CLEAR <fs_char>-CharcValue.  " Always return empty value — user fills it
            ENDLOOP.

            lv_res-IsSuccess = 'true'.

          CATCH cx_root INTO DATA(lx_err).
            lv_res-IsSuccess    = 'false'.
            lv_res-ErrorMessage = lx_err->get_text( ).
        ENDTRY.

        " Serialize to JSON
        DATA(lv_json) = xco_cp_json=>data->from_abap( lv_res )->to_string( ).

        " Fix key casing (same pattern as your existing class)
        REPLACE ALL OCCURRENCES OF '"ISSUCCESS"'            IN lv_json WITH '"IsSuccess"'.
        REPLACE ALL OCCURRENCES OF '"ERRORMESSAGE"'         IN lv_json WITH '"ErrorMessage"'.
        REPLACE ALL OCCURRENCES OF '"BATCHCLASSIFICATIONS"' IN lv_json WITH '"BatchClassifications"'.
        REPLACE ALL OCCURRENCES OF '"MATERIAL"'             IN lv_json WITH '"Material"'.
        REPLACE ALL OCCURRENCES OF '"CHARCINTERNALID"'      IN lv_json WITH '"CharcInternalID"'.
        REPLACE ALL OCCURRENCES OF '"CHARACTERISTIC"'       IN lv_json WITH '"Characteristic"'.
        REPLACE ALL OCCURRENCES OF '"CHARCDESCRIPTION"'     IN lv_json WITH '"CharcDescription"'.
        REPLACE ALL OCCURRENCES OF '"CHARCVALUE"'           IN lv_json WITH '"CharcValue"'.

        response->set_status( i_code = 200 i_reason = 'OK' ).
        response->set_text( lv_json ).
        response->set_header_field(
          i_name  = 'Content-Type'
          i_value = 'application/json'
        ).

      WHEN OTHERS.
        response->set_status( i_code = 405 i_reason = 'Method Not Allowed' ).
        response->set_text( 'Only POST method is supported' ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
