class ZCL_HTTP_POST_GOODS_ISSUE definition
  public
  create public .

PUBLIC SECTION.

  TYPES: BEGIN OF ty_res_head,
           MaterialDocument     TYPE mblnr,
           MaterialDocumentYear TYPE gjahr,
           ErrorMessage         TYPE string,
           IsSuccess            TYPE string,
         END OF ty_res_head.



  INTERFACES if_http_service_extension .
  METHODS: postMIGO
    IMPORTING
      VALUE(request) TYPE REF TO if_web_http_request
    RETURNING VALUE(lv_res_body) TYPE ty_res_head.

protected section.
private section.
ENDCLASS.



CLASS ZCL_HTTP_POST_GOODS_ISSUE IMPLEMENTATION.


   METHOD if_http_service_extension~handle_request.
     CASE request->get_method( ).
       WHEN CONV string( if_web_http_client=>post ).
         DATA(lv_res_body) =  postMIGO( request = request  ).
         DATA(res_text) = xco_cp_json=>data->from_abap( lv_res_body )->to_string(  ).

         "================ MANUAL KEY FORMATTING =================
         REPLACE ALL OCCURRENCES OF '"MATERIALDOCUMENTYEAR"'      IN res_text WITH '"MaterialDocumentYear"'.
         REPLACE ALL OCCURRENCES OF '"MATERIALDOCUMENT"'      IN res_text WITH '"MaterialDocument"'.
         REPLACE ALL OCCURRENCES OF '"ERRORMESSAGE"'  IN res_text WITH '"ErrorMessage"'.
         REPLACE ALL OCCURRENCES OF '"ISSUCCESS"'    IN res_text WITH '"IsSuccess"'.

         response->set_status( i_code = 200 i_reason = 'OK' ).
         response->set_text( res_text ).
         response->set_header_field( i_name = 'Content-Type' i_value = 'application/json' ).
       WHEN OTHERS.
         response->set_status( i_code = 405 i_reason = 'Method Not Allowed' ).
         response->set_text( 'Only POST method is supported' ).
     ENDCASE.
   ENDMETHOD.


   METHOD postMIGO.
     DATA: lv_req_body TYPE ty_req_body.
     DATA(lv_body) = request->get_text( ).

     /ui2/cl_json=>deserialize(
          EXPORTING
            json = lv_body
          CHANGING
            data = lv_req_body
     ).

     TRY.

         DATA(migocid) = zcl_uniqidgen=>getCID( ).

         LOOP AT lv_req_body-batchclassifications INTO DATA(batch_line1).
           DATA material TYPE c LENGTH 18.
           material = |{ batch_line1-Material ALPHA = IN }|.

           SELECT SINGLE FROM I_BatchCharacteristicTP_2 AS a
           LEFT JOIN I_BatchCharacteristicValueTP_2 AS c ON c~Batch = a~batch AND c~Material = a~Material AND
                                                            c~CharcInternalID = a~CharcInternalID AND c~BatchIdentifyingPlant = a~BatchIdentifyingPlant
           LEFT JOIN I_ClfnCharacteristic AS b ON a~CharcInternalID = b~CharcInternalID
           FIELDS b~CharcInternalID,b~CharcDataType,c~CharcFromDate,c~CharcFromTime,c~CharcValue, c~CharcFromDecimalValue,c~CharcFromNumericValue,
                  c~ClfnCharcValuePositionNumber, c~Batch, a~BatchIdentifyingPlant
           WHERE a~Material = @material AND a~Batch = @batch_line1-Batch AND a~CharcInternalID = @batch_line1-CharcInternalID
           INTO @DATA(lv_charc_id) PRIVILEGED ACCESS.

           IF lv_charc_id-CharcInternalID IS NOT INITIAL.
*             Update
             IF batch_line1-CharcValue IS INITIAL.
               CONTINUE.
             ENDIF.

             IF lv_charc_id-Batch IS NOT INITIAL.

               " Update Logic for Numeric Characteristics
               IF lv_charc_id-CharcDataType = 'CHAR'.
                 MODIFY ENTITY I_BatchCharacteristicValueTP_2
                    UPDATE FIELDS ( CharcValue )
                    WITH VALUE #( (
                                      Batch = batch_line1-Batch
                                      Material = material
                                      BatchIdentifyingPlant = lv_charc_id-BatchIdentifyingPlant
                                      CharcInternalID = batch_line1-CharcInternalID
                                      ClfnCharcValuePositionNumber = lv_charc_id-ClfnCharcValuePositionNumber
                                      CharcValue = COND #( WHEN lv_charc_id-CharcDataType = 'CHAR' THEN batch_line1-CharcValue
                                                          ELSE lv_charc_id-CharcValue )
                                  %control = VALUE #(
                                      CharcValue = cl_abap_behv=>flag_changed
                                    )
                                 ) )
                    MAPPED DATA(lt_mapped)
                    REPORTED DATA(lt_reported)
                    FAILED DATA(lt_failed).

               ELSE.
                 MODIFY ENTITY I_BatchCharacteristicValueTP_2
                  UPDATE FIELDS ( CharcFromNumericValue )
                  WITH VALUE #( (
                                    Batch = batch_line1-Batch
                                    Material = material
                                    BatchIdentifyingPlant = lv_charc_id-BatchIdentifyingPlant
                                    CharcInternalID = batch_line1-CharcInternalID
                                    ClfnCharcValuePositionNumber = lv_charc_id-ClfnCharcValuePositionNumber
                                    CharcFromNumericValue = COND #( WHEN batch_line1-CharcValue IS NOT INITIAL THEN batch_line1-CharcValue
                                                                   ELSE lv_charc_id-CharcFromNumericValue )
                               ) )
                  MAPPED lt_mapped
                  REPORTED lt_reported
                  FAILED lt_failed.
               ENDIF.
             ELSE.

               IF lv_charc_id-CharcDataType = 'CHAR' .

                 MODIFY ENTITY I_BatchCharacteristicTP_2
                   CREATE BY \_BatchCharacteristicValueTP
                   FIELDS ( Batch Material BatchIdentifyingPlant CharcInternalID CharcValueIntervalType CharcFromNumericValue CharcFromDate CharcFromDecimalValue CharcFromTime CharcValue    )
                   AUTO FILL CID
                   WITH VALUE #( (
                                         Batch = batch_line1-Batch
                                         Material = material
                                         BatchIdentifyingPlant = lv_charc_id-BatchIdentifyingPlant
                                         CharcInternalID = batch_line1-CharcInternalID
                                         %target = VALUE #( (
                                             CharcValueIntervalType = '1'
                                             CharcValue = COND #( WHEN lv_charc_id-CharcDataType = 'CHAR' THEN batch_line1-CharcValue
                                                                 ELSE lv_charc_id-CharcValue )
                                             %control = VALUE #(
                                                 CharcValue = cl_abap_behv=>flag_changed
                                                 CharcValueIntervalType = cl_abap_behv=>flag_changed
                                               )
                                        ) )
                   ) )
                   MAPPED lt_mapped
                   REPORTED lt_reported
                   FAILED lt_failed.
               ELSE .
                 MODIFY ENTITY I_BatchCharacteristicTP_2
                 CREATE BY \_BatchCharacteristicValueTP
                 FIELDS ( Batch Material BatchIdentifyingPlant CharcInternalID CharcValueIntervalType CharcFromNumericValue )
                 AUTO FILL CID
                 WITH VALUE #( (
                                       Batch = batch_line1-Batch
                                       Material = material
                                       BatchIdentifyingPlant = lv_charc_id-BatchIdentifyingPlant
                                       CharcInternalID = batch_line1-CharcInternalID
                                       %target = VALUE #( (
                                           CharcValueIntervalType = '1'
                                           CharcFromNumericValue = COND #( WHEN batch_line1-CharcValue IS NOT INITIAL THEN batch_line1-CharcValue
                                                                          ELSE lv_charc_id-CharcFromNumericValue )
                                           %control = VALUE #(
                                               CharcFromNumericValue = cl_abap_behv=>flag_changed
                                               CharcValueIntervalType = cl_abap_behv=>flag_changed
                                             )
                                      ) )
                 ) )
                 MAPPED lt_mapped
                 REPORTED lt_reported
                 FAILED lt_failed.
               ENDIF.
             ENDIF.

             IF lt_failed IS INITIAL.
               COMMIT ENTITIES RESPONSES
                 FAILED   DATA(failed_commit_gd_item)
                 REPORTED DATA(reported_commit_gd_item).
             ELSE.
               ROLLBACK ENTITIES.
             ENDIF.

             IF lt_failed  IS NOT INITIAL OR failed_commit_gd_item IS NOT INITIAL.

               " Handle errors
               DATA lv_error TYPE string.

               IF lines( lt_reported-batchcharacteristicvalue ) > 0.
                 lv_error = |{ sy-msgid } { sy-msgno }|.
               ENDIF.

               LOOP AT lt_reported-batchcharacteristicvalue ASSIGNING FIELD-SYMBOL(<fs_error1>).
                 lv_error = | { <fs_error1>-%msg->if_message~get_text( ) } |.
               ENDLOOP.

               LOOP AT lt_reported-batchcharacteristic ASSIGNING FIELD-SYMBOL(<fs_error2>).
                 lv_error = | { <fs_error2>-%msg->if_message~get_text( ) } |.
               ENDLOOP.

               LOOP AT reported_commit_gd_item ASSIGNING FIELD-SYMBOL(<fs_error>).
                 lv_error = | { <fs_error>-root_name } |.
               ENDLOOP.

               lv_res_body-IsSuccess = 'false'.
               lv_res_body-ErrorMessage = |Batch Characteristic creation failed for Material { material } and Batch { batch_line1-Batch } with Characteristic ID| &&
                                           | { batch_line1-CharcInternalID }. Please maintain the batch characteristic manually in SAP and retry. Error Details: { lv_error } |.
               RETURN.
             ENDIF.
           ELSE.
*            Creation Not Enabled for Batch Characteristic, Log Error
             lv_res_body-IsSuccess = 'false'.
             lv_res_body-ErrorMessage = |Batch Characteristic creation is not enabled for Material { material } and Batch { batch_line1-Batch } with Characteristic ID| &&
                                         | { batch_line1-CharcInternalID }. Please maintain the batch characteristic manually in SAP and retry.|.
             RETURN.

           ENDIF.
         ENDLOOP.

         LOOP AT lv_req_body-proddivideditem INTO DATA(issue_line1).
           CLEAR material.
           material = |{ issue_line1-material ALPHA = IN }|.
           issue_line1-material = material.

                  if issue_line1-unit = 'NOs'.
              issue_line1-unit = 'NOS'.
              endIF.

           MODIFY lv_req_body-proddivideditem FROM issue_line1.
         ENDLOOP.

         MODIFY ENTITIES OF i_materialdocumenttp
         ENTITY materialdocument
         CREATE FROM VALUE #( (
             %cid                          =  migocid
             postingdate                   =  lv_req_body-postingdate
             documentdate                  =  lv_req_body-documentdate
             goodsmovementcode             =  '03'
             MaterialDocumentHeaderText    =  lv_req_body-headertext
             ReferenceDocument             =  lv_req_body-referencedocument
             %control = VALUE #(
                 postingdate           = cl_abap_behv=>flag_changed
                 documentdate          = cl_abap_behv=>flag_changed
                 goodsmovementcode     = cl_abap_behv=>flag_changed
                 MaterialDocumentHeaderText = cl_abap_behv=>flag_changed
                 ReferenceDocument     = cl_abap_behv=>flag_changed
               )
             ) )
             CREATE BY \_materialdocumentitem
             FROM VALUE #( (
                     %cid_ref = migocid
                     %target = VALUE #( FOR issue_line IN lv_req_body-proddivideditem INDEX INTO i (
                           %cid =  |{ migocid }{ i WIDTH = 3 ALIGN = RIGHT PAD = '0' }|
                            plant                              =  issue_line-plant
                            material                           =  issue_line-material
                            goodsmovementtype                  =  issue_line-movementtype
                            storagelocation                    =  issue_line-location
                            batch                              =  issue_line-batch
                            quantityinentryunit                =  issue_line-quantity
                            entryunit                          =  issue_line-unit
                            ManufacturingOrder                 =  |{ issue_line-manufacturingorder ALPHA = IN }|
                            MaterialDocumentItemText           = |{ issue_line-convertedquantity } { issue_line-alternativeunit }|
                            %control = VALUE #(
                                plant = cl_abap_behv=>flag_changed
                                material = cl_abap_behv=>flag_changed
                                goodsmovementtype = cl_abap_behv=>flag_changed
                                storagelocation = cl_abap_behv=>flag_changed
                                goodsmovementrefdoctype = cl_abap_behv=>flag_changed
                                batch = cl_abap_behv=>flag_changed
                                quantityinentryunit = cl_abap_behv=>flag_changed
                                entryunit = cl_abap_behv=>flag_changed
                                ManufacturingOrder = cl_abap_behv=>flag_changed
                                MaterialDocumentItemText = cl_abap_behv=>flag_changed
                           )
                       ) )
                    ) )
         MAPPED   DATA(ls_create_mappedi2)
         FAILED   DATA(ls_create_failedi2)
         REPORTED DATA(ls_create_reportedi2).

         IF ls_create_failedi2 IS INITIAL.

           COMMIT ENTITIES BEGIN
           RESPONSE OF i_materialdocumenttp
           FAILED DATA(commit_failedi2)
           REPORTED DATA(commit_reportedi2).

           IF ls_create_failedi2 IS INITIAL AND commit_failedi2 IS INITIAL AND lines( ls_create_mappedi2-materialdocument ) > 0.
             LOOP AT ls_create_mappedi2-materialdocument ASSIGNING FIELD-SYMBOL(<fs_migo>).
               CONVERT KEY OF i_materialdocumenttp FROM <fs_migo>-%pid TO <fs_migo>-%key.
               DATA(migo_no) = <fs_migo>-%key-materialdocument.
               DATA(migo_year) = <fs_migo>-%key-materialdocumentyear.
               lv_res_body-IsSuccess = 'true'.
             ENDLOOP.

           ELSE.
             ROLLBACK ENTITIES.
           ENDIF.

           COMMIT ENTITIES END.
         ENDIF.


         IF migo_no IS INITIAL.

           " Handle errors
           CLEAR lv_error.

           IF lines( commit_reportedi2-materialdocument ) > 0.
             lv_error = |{ sy-msgid } { sy-msgno }|.
           ENDIF.

           LOOP AT ls_create_reportedi2-materialdocumentitem ASSIGNING FIELD-SYMBOL(<fs_error5>).
             lv_error = | { <fs_error5>-%msg->if_message~get_text( ) } |.
           ENDLOOP.

           LOOP AT ls_create_reportedi2-materialdocumentitem ASSIGNING FIELD-SYMBOL(<fs_error6>).
             lv_error = | { <fs_error6>-%msg->if_message~get_text( ) } |.
           ENDLOOP.

           LOOP AT commit_reportedi2-materialdocument ASSIGNING FIELD-SYMBOL(<fs_error7>).
             lv_error = | { <fs_error7>-%msg->if_message~get_text( ) } |.
           ENDLOOP.

           LOOP AT commit_reportedi2-materialdocumentitem ASSIGNING FIELD-SYMBOL(<fs_error8>).
             lv_error = | { <fs_error8>-%msg->if_message~get_text( ) } |.
           ENDLOOP.
           lv_res_body-IsSuccess = 'false'.

         ENDIF.

         lv_res_body-MaterialDocument = migo_no.
         lv_res_body-MaterialDocumentYear = migo_year.
         lv_res_body-errormessage = lv_error.

       CATCH cx_root INTO DATA(lx_error).
         lv_res_body-IsSuccess = 'false'.
         lv_res_body-ErrorMessage = lx_error->get_text( ).
     ENDTRY.
   ENDMETHOD.
ENDCLASS.
