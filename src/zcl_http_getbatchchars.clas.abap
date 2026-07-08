class ZCL_HTTP_GETBATCHCHARS definition
  public
  create public .

public section.

  TYPES: tt_res TYPE STANDARD TABLE OF zi_batch_characters WITH DEFAULT KEY.

  interfaces IF_HTTP_SERVICE_EXTENSION .
    METHODS: fetchDetails
    IMPORTING
      VALUE(request) TYPE REF TO if_web_http_request
    RETURNING VALUE(lv_res_body) TYPE tt_res.

protected section.
private section.
ENDCLASS.



CLASS ZCL_HTTP_GETBATCHCHARS IMPLEMENTATION.


   METHOD if_http_service_extension~handle_request.
     CASE request->get_method( ).
       WHEN CONV string( if_web_http_client=>get ).
         DATA(lv_res_body) =  fetchDetails( request = request  ).
         DATA(res_text) = xco_cp_json=>data->from_abap( lv_res_body )->to_string(  ).

         "================ MANUAL KEY FORMATTING =================
         REPLACE ALL OCCURRENCES OF '"MATERIAL"'      IN res_text WITH '"Material"'.
         REPLACE ALL OCCURRENCES OF '"BATCH"'      IN res_text WITH '"Batch"'.
         REPLACE ALL OCCURRENCES OF '"CHARCINTERNALID"'  IN res_text WITH '"CharcInternalID"'.
         REPLACE ALL OCCURRENCES OF '"CHARACTERISTIC"'    IN res_text WITH '"Characteristic"'.
         REPLACE ALL OCCURRENCES OF '"CHARCDESCRIPTION"'    IN res_text WITH '"CharcDescription"'.
         REPLACE ALL OCCURRENCES OF '"CHARCVALUE"'    IN res_text WITH '"CharcValue"'.

         response->set_status( i_code = 200 i_reason = 'OK' ).
         response->set_text( res_text ).
         response->set_header_field( i_name = 'Content-Type' i_value = 'application/json' ).
       WHEN OTHERS.
         response->set_status( i_code = 405 i_reason = 'Method Not Allowed' ).
         response->set_text( 'Only GET method is supported' ).
     ENDCASE.
   ENDMETHOD.


   METHOD fetchDetails.
     DATA:Material TYPE c LENGTH 18,
          Batch    TYPE c LENGTH 10.
     Material = request->get_header_field( 'Material' ).
     Batch = request->get_header_field( 'Batch' ).
     Material = |{ Material ALPHA = IN }|.
     Batch = |{ Batch ALPHA = IN }|.

     SELECT FROM I_BatchCharacteristicTP_2 AS a
       LEFT JOIN I_BatchCharacteristicValueTP_2 AS v ON a~Material = v~Material AND a~Batch = v~Batch AND a~CharcInternalID = v~CharcInternalID
       LEFT JOIN I_ClfnCharacteristic AS b ON a~CharcInternalID = b~CharcInternalID
       LEFT OUTER JOIN I_ClfnCharcDescForKeyDate( P_KeyDate = @( cl_abap_context_info=>get_system_date(  ) ) ) AS c ON a~CharcInternalID = c~CharcInternalID
                                       AND c~Language = @sy-langu
       LEFT JOIN I_ProductDescription AS d ON a~Material = d~Product AND d~Language = @sy-langu
       FIELDS a~Material, a~Batch, a~CharcInternalID,  b~Characteristic, c~CharcDescription,
       CASE b~CharcDataType
             WHEN 'NUM'  THEN CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
             WHEN 'CHAR' THEN CAST( v~CharcValue AS CHAR( 50 ) )
             WHEN 'DATE' THEN CAST( v~CharcFromDate AS CHAR( 50 ) )
             WHEN 'TIME' THEN CAST( v~CharcFromTime AS CHAR( 50 ) )
             ELSE CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
       END AS CharcValue, d~ProductDescription as ProductName
       WHERE a~Material = @Material AND a~Batch = @Batch
       ORDER BY a~Material, a~Batch, a~CharcInternalID
       INTO TABLE @DATA(lt_batch_chars) PRIVILEGED ACCESS.


     IF sy-subrc = 0.
       lv_res_body = CORRESPONDING #( lt_batch_chars ).
     ELSE.
*       SELECT SINGLE FROM I_BatchCharacteristicTP_2 AS a
*        FIELDS a~Material, a~Batch
*        WHERE a~Material = @Material AND a~Batch NE @Batch
*        INTO @DATA(ls_batch_chars) PRIVILEGED ACCESS.
*       IF sy-subrc = 0.
*         SELECT FROM I_BatchCharacteristicTP_2 AS a
*           LEFT JOIN I_BatchCharacteristicValueTP_2 AS v ON a~Material = v~Material AND a~Batch = v~Batch AND a~CharcInternalID = v~CharcInternalID
*           LEFT JOIN I_ClfnCharacteristic AS b ON a~CharcInternalID = b~CharcInternalID
*           LEFT OUTER JOIN I_ClfnCharcDescForKeyDate( P_KeyDate = @( cl_abap_context_info=>get_system_date(  ) ) ) AS c ON a~CharcInternalID = c~CharcInternalID
*                                           AND c~Language = @sy-langu
*           LEFT JOIN I_producttext AS d ON a~Material = d~Product AND d~Language = @sy-langu
*           FIELDS a~Material, a~Batch, a~CharcInternalID,  b~Characteristic, c~CharcDescription,
*           CASE b~CharcDataType
*                 WHEN 'NUM'  THEN CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
*                 WHEN 'CHAR' THEN CAST( v~CharcValue AS CHAR( 50 ) )
*                 WHEN 'DATE' THEN CAST( v~CharcFromDate AS CHAR( 50 ) )
*                 WHEN 'TIME' THEN CAST( v~CharcFromTime AS CHAR( 50 ) )
*                 ELSE CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
*           END AS CharcValue,d~ProductName
*           WHERE a~Material = @Material AND a~Batch = @ls_batch_chars-Batch
*           ORDER BY a~Material, a~Batch, a~CharcInternalID
*           INTO TABLE @lt_batch_chars PRIVILEGED ACCESS.
*
*
*         lv_res_body = CORRESPONDING #( lt_batch_chars ).
*       ENDIF.
     ENDIF.
     LOOP AT lv_res_body INTO DATA(ls_res_body).
       ls_res_body-Material = |{ ls_res_body-Material ALPHA = OUT }|.
       ls_res_body-Batch = Batch.
       MODIFY lv_res_body FROM ls_res_body.
     ENDLOOP.

   ENDMETHOD.
ENDCLASS.
