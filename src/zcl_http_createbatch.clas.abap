class ZCL_HTTP_CREATEBATCH definition
  public
  create public .

PUBLIC SECTION.

  TYPES:BEGIN OF ty_items_req_data,
          index              TYPE i,
          Material           TYPE c LENGTH 18,
          ProductName        TYPE string,
          Plant              TYPE werks_d,
          Quantity           TYPE p LENGTH 8 DECIMALS 3,
          unit               TYPE string,
          Batch              TYPE charg_d,
          MoveType           TYPE string,
          Location           TYPE lgort_d,
          ManufacturingOrder TYPE aufnr,
        END OF ty_items_req_data.



  TYPES: tt_res TYPE STANDARD TABLE OF ty_items_req_data WITH DEFAULT KEY,
         tt_batch_class_res TYPE STANDARD TABLE OF zi_batch_characters WITH DEFAULT KEY.


  TYPES:BEGIN OF ty_res,
          IsSuccess    TYPE string,
          ErrorMessage TYPE string,
          items        TYPE tt_res,
          BatchClassifications TYPE tt_batch_class_res,
        END OF ty_res.

  INTERFACES if_http_service_extension .
  METHODS: fetchDetails
    IMPORTING
              VALUE(request)     TYPE REF TO if_web_http_request
    RETURNING VALUE(lv_res_body) TYPE ty_res.
protected section.
private section.
ENDCLASS.



CLASS ZCL_HTTP_CREATEBATCH IMPLEMENTATION.


   METHOD if_http_service_extension~handle_request.
     CASE request->get_method( ).
       WHEN CONV string( if_web_http_client=>post ).
         DATA(lv_res_body) =  fetchDetails( request = request  ).
         DATA(res_text) = xco_cp_json=>data->from_abap( lv_res_body )->to_string(  ).

         "================ MANUAL KEY FORMATTING =================
         REPLACE ALL OCCURRENCES OF '"INDEX"' IN res_text WITH '"Index"'.
         REPLACE ALL OCCURRENCES OF '"MATERIAL"' IN res_text WITH '"Material"'.
         REPLACE ALL OCCURRENCES OF '"PRODUCTNAME"' IN res_text WITH '"ProductName"'.
         REPLACE ALL OCCURRENCES OF '"PLANT"' IN res_text WITH '"Plant"'.
         REPLACE ALL OCCURRENCES OF '"QUANTITY"' IN res_text WITH '"Quantity"'.
         REPLACE ALL OCCURRENCES OF '"UNIT"' IN res_text WITH '"Unit"'.
         REPLACE ALL OCCURRENCES OF '"BATCH"' IN res_text WITH '"Batch"'.
         REPLACE ALL OCCURRENCES OF '"MOVETYPE"' IN res_text WITH '"MoveType"'.
         REPLACE ALL OCCURRENCES OF '"LOCATION"' IN res_text WITH '"Location"'.
         REPLACE ALL OCCURRENCES OF '"MANUFACTURINGORDER"' IN res_text WITH '"ManufacturingOrder"'.
         REPLACE ALL OCCURRENCES OF '"ISSUCCESS"' IN res_text WITH '"IsSuccess"'.
         REPLACE ALL OCCURRENCES OF '"ERRORMESSAGE"' IN res_text WITH '"ErrorMessage"'.
         REPLACE ALL OCCURRENCES OF '"ITEMS"' IN res_text WITH '"Items"'.
         REPLACE ALL OCCURRENCES OF '"BATCHCLASSIFICATIONS"' IN res_text WITH '"BatchClassifications"'.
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
     DATA: lv_req_body TYPE tt_res,
           lt_res_body TYPE tt_res,
           ls_res_body TYPE ty_items_req_data.
     DATA(lv_body) = request->get_text( ).

     /ui2/cl_json=>deserialize(
          EXPORTING
            json = lv_body
          CHANGING
            data = lv_req_body
     ).

     TRY.

         LOOP AT lv_req_body INTO DATA(ls_req_body).
           ls_req_body-material = |{ ls_req_body-material ALPHA = IN }|.

           IF ls_req_body-batch IS NOT INITIAL.
             ls_res_body = CORRESPONDING #( ls_req_body ).
             ls_res_body-material = |{ ls_res_body-material ALPHA = OUT }|.
             APPEND ls_res_body TO lt_res_body.
             CLEAR ls_res_body.
             CONTINUE.
           ENDIF.

           DATA(cid) = zcl_uniqidgen=>getcid(  ).
           MODIFY ENTITIES OF I_BatchTP_2
           ENTITY Batch
           CREATE FIELDS ( Material BatchIdentifyingPlant )
           WITH VALUE #( ( %cid = cid
                            Material                       = ls_req_body-material
                            BatchIdentifyingPlant          = ''
                            %control-Material              = cl_abap_behv=>flag_changed
                            %control-BatchIdentifyingPlant = cl_abap_behv=>flag_changed ) )
           ENTITY Batch
           CREATE BY \_BatchPlantTP
           FIELDS ( Material Plant )
           WITH VALUE #( ( %cid_ref = cid
                           Batch = space
                           Material                               = ls_req_body-material
                           %target = VALUE #( ( %cid              = zcl_uniqidgen=>getcid(  )
                                                 Plant            = ls_req_body-plant
                                                 %control-Plant   = cl_abap_behv=>flag_changed
                                         ) )
                           ) )
           MAPPED   DATA(ls_create_mappedi2)
           FAILED   DATA(ls_create_failedi2)
           REPORTED DATA(ls_create_reportedi2).

           IF ls_create_failedi2 IS INITIAL.

             COMMIT ENTITIES BEGIN
             RESPONSE OF I_BatchTP_2
             FAILED DATA(commit_failedi2)
             REPORTED DATA(commit_reportedi2).

             IF ls_create_failedi2 IS INITIAL AND commit_failedi2 IS INITIAL AND lines( ls_create_mappedi2-batch ) > 0.
               LOOP AT ls_create_mappedi2-batch ASSIGNING FIELD-SYMBOL(<fs_migo>).
                 DATA(batch) = <fs_migo>-%key-Batch.
               ENDLOOP.

             ELSE.
               ROLLBACK ENTITIES.
             ENDIF.

             COMMIT ENTITIES END.
           ENDIF.


           IF batch IS NOT INITIAL.
             ls_res_body = CORRESPONDING #( ls_req_body ).
             ls_res_body-material = |{ ls_res_body-material ALPHA = OUT }|.
             ls_res_body-batch = batch.
             APPEND ls_res_body TO lt_res_body.
             CLEAR ls_res_body.


             SELECT FROM I_BatchCharacteristicTP_2 AS a
             LEFT JOIN I_BatchCharacteristicValueTP_2 AS v ON a~Material = v~Material AND a~Batch = v~Batch AND a~CharcInternalID = v~CharcInternalID
             LEFT JOIN I_ClfnCharacteristic AS b ON a~CharcInternalID = b~CharcInternalID
             LEFT OUTER JOIN I_ClfnCharcDescForKeyDate( P_KeyDate = @( cl_abap_context_info=>get_system_date(  ) ) ) AS c ON a~CharcInternalID = c~CharcInternalID
                                             AND c~Language = @sy-langu
             FIELDS a~Material, a~Batch, a~CharcInternalID,  b~Characteristic, c~CharcDescription,
             CASE b~CharcDataType
                   WHEN 'NUM'  THEN CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
                   WHEN 'CHAR' THEN CAST( v~CharcValue AS CHAR( 50 ) )
                   WHEN 'DATE' THEN CAST( v~CharcFromDate AS CHAR( 50 ) )
                   WHEN 'TIME' THEN CAST( v~CharcFromTime AS CHAR( 50 ) )
                   ELSE CAST( v~CharcFromDecimalValue AS CHAR( 50 ) )
             END AS CharcValue
             WHERE a~Material = @ls_req_body-material AND a~Batch = @Batch
             ORDER BY a~Material, a~Batch, a~CharcInternalID
             APPENDING CORRESPONDING FIELDS OF TABLE @lv_res_body-BatchClassifications.

           ELSE.
             " Handle errors
             DATA lv_error TYPE string.

             IF lines( commit_reportedi2-batch ) > 0.
               lv_error = |{ sy-msgid } { sy-msgno }|.
             ENDIF.

             LOOP AT ls_create_reportedi2-batch ASSIGNING FIELD-SYMBOL(<fs_error3>).
               lv_error = | { <fs_error3>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT ls_create_reportedi2-batchplant ASSIGNING FIELD-SYMBOL(<fs_error4>).
               lv_error = | { <fs_error4>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT commit_reportedi2-batch ASSIGNING FIELD-SYMBOL(<fs_error>).
               lv_error = | { <fs_error>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT commit_reportedi2-batchcharacteristic ASSIGNING FIELD-SYMBOL(<fs_error6>).
               lv_error = | { <fs_error6>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT commit_reportedi2-batchplant ASSIGNING FIELD-SYMBOL(<fs_error1>).
               lv_error = | { <fs_error1>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT commit_reportedi2-batchcharacteristic ASSIGNING FIELD-SYMBOL(<fs_error5>).
               lv_error = | { <fs_error5>-%msg->if_message~get_text( ) } |.
             ENDLOOP.
             lv_res_body-IsSuccess = 'false'.
             lv_res_body-errormessage = lv_error.
             lv_res_body-items = CORRESPONDING #( lt_res_body ).
             RETURN.
           ENDIF.

         ENDLOOP.
         lv_res_body-IsSuccess = 'false'.
         lv_res_body-errormessage = lv_error.
         lv_res_body-items = CORRESPONDING #( lt_res_body ).
       CATCH cx_root INTO DATA(lx_error).
         lv_res_body-IsSuccess = 'false'.
         lv_res_body-ErrorMessage = lx_error->get_text( ).
     ENDTRY.
   ENDMETHOD.
ENDCLASS.
