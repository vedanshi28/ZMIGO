class ZCL_HTTP_POST_GOODS_RCPT definition
  public
  create public .

public section.

  interfaces IF_HTTP_SERVICE_EXTENSION .
  TYPES: BEGIN OF ty_res_head,
           MaterialDocument     TYPE mblnr,
           MaterialDocumentYear TYPE gjahr,
           ErrorMessage         TYPE string,
           IsSuccess            TYPE string,
         END OF ty_res_head.

  METHODS: postMIGO
    IMPORTING
      VALUE(request) TYPE REF TO if_web_http_request
    RETURNING VALUE(lv_res_body) TYPE ty_res_head.
protected section.
private section.
ENDCLASS.



CLASS ZCL_HTTP_POST_GOODS_RCPT IMPLEMENTATION.


   METHOD if_http_service_extension~handle_request.
     CASE request->get_method( ).
       WHEN CONV string( if_web_http_client=>post ).
         DATA(lv_res_body) =  postMIGO( request = request  ).
         DATA(res_text) = xco_cp_json=>data->from_abap( lv_res_body )->to_string(  ).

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


         DATA tot_qty TYPE p LENGTH 13 DECIMALS 3.
         LOOP AT lv_req_body-proditems INTO DATA(issue_line1).
           CLEAR material.
           material = |{ issue_line1-material ALPHA = IN }|.
           issue_line1-material = material.
           tot_qty += issue_line1-quantity.

              if issue_line1-unit = 'NOs'.
              issue_line1-unit = 'NOS'.
              endIF.

           MODIFY lv_req_body-proditems FROM issue_line1.
         ENDLOOP.

         MODIFY ENTITIES OF i_materialdocumenttp
         ENTITY materialdocument
         CREATE FROM VALUE #( (
             %cid                          =  migocid
             postingdate                   =  lv_req_body-postingdate
             documentdate                  =  lv_req_body-documentdate
             goodsmovementcode             =  '02'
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
                     %target = VALUE #( FOR issue_line IN lv_req_body-proditems INDEX INTO i (
                           %cid =  |{ migocid }{ i WIDTH = 3 ALIGN = RIGHT PAD = '0' }|
                            plant                              =  issue_line-plant
                            material                           =  issue_line-material
                            goodsmovementtype                  =  issue_line-MoveType
                            storagelocation                    =  issue_line-location
                            batch                              =  issue_line-batch
                            quantityinentryunit                =  issue_line-quantity
                            entryunit                          =  issue_line-unit
*                            QuantityInBaseUnit                 =  issue_line-convertedquantity
                            MaterialDocumentItemText           = |{ issue_line-convertedquantity } { issue_line-alternativeunit }|
*                            MaterialBaseUnit                   =  issue_line-alternativeunit
                            GoodsMovementRefDocType            =  'F'
                            ManufacturingOrder                 =  |{ issue_line-manufacturingorder ALPHA = IN }|
                            %control = VALUE #(
                                plant = cl_abap_behv=>flag_changed
                                material = cl_abap_behv=>flag_changed
                                goodsmovementtype = cl_abap_behv=>flag_changed
                                storagelocation = cl_abap_behv=>flag_changed
                                batch = cl_abap_behv=>flag_changed
                                quantityinentryunit = cl_abap_behv=>flag_changed
                                goodsmovementrefdoctype = cl_abap_behv=>flag_changed
                                entryunit = cl_abap_behv=>flag_changed
                                ManufacturingOrder = cl_abap_behv=>flag_changed
                                QuantityInBaseUnit = cl_abap_behv=>Flag_changed
                                MaterialBaseUnit   = cl_abap_behv=>flag_changed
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

           LOOP AT ls_create_reportedi2-materialdocumentitem ASSIGNING FIELD-SYMBOL(<fs_error30>).
             lv_error = | { <fs_error30>-%msg->if_message~get_text( ) } |.
           ENDLOOP.

           LOOP AT ls_create_reportedi2-materialdocumentitem ASSIGNING FIELD-SYMBOL(<fs_error40>).
             lv_error = | { <fs_error40>-%msg->if_message~get_text( ) } |.
           ENDLOOP.


           LOOP AT commit_reportedi2-materialdocument ASSIGNING FIELD-SYMBOL(<fs_error0>).
             lv_error = | { <fs_error0>-%msg->if_message~get_text( ) } |.
           ENDLOOP.

           LOOP AT commit_reportedi2-materialdocumentitem ASSIGNING FIELD-SYMBOL(<fs_error10>).
             lv_error = | { <fs_error10>-%msg->if_message~get_text( ) } |.
           ENDLOOP.
           lv_res_body-IsSuccess = 'false'.

         ENDIF.


         IF lv_error IS INITIAL.
           DATA: mfgorder          TYPE aufnr,
                 mfgorderoperation TYPE c LENGTH 4,
                 plant             TYPE c LENGTH 4.
           plant =   lv_req_body-proditems[ 1 ]-plant.
           mfgorder = |{ lv_req_body-proditems[ 1 ]-manufacturingorder ALPHA = IN }|.



           SELECT SINGLE FROM I_ManufacturingOrder WITH PRIVILEGED ACCESS AS a
               INNER JOIN I_ProductionOrder WITH PRIVILEGED ACCESS AS f  ON f~ProductionOrder = a~ManufacturingOrder
               INNER JOIN I_ProductionOrderItem WITH PRIVILEGED ACCESS AS g ON f~ProductionOrder = g~ProductionOrder
               INNER JOIN I_ManufacturingOrderOperation WITH PRIVILEGED ACCESS AS c ON a~MfgOrderInternalID = c~MfgOrderInternalID
               INNER JOIN I_workCenter WITH PRIVILEGED ACCESS AS d ON c~WorkCenterTypeCode_2 = d~WorkCenterTypeCode
                                          AND c~WorkCenterInternalID = d~WorkCenterInternalID
               FIELDS a~Product,a~ManufacturingOrder,a~ProductionPlant,c~ManufacturingOrderOperation_2,d~WorkCenter,
                      c~ManufacturingOrderSequence,c~MfgOrderOperationText,c~OperationConfirmation,a~BillOfOperationsGroup,
                      g~OverdelivTolrtdLmtRatioInPct, c~OpTotConfdYieldQtyInOrdQtyUnit, c~OperationControlProfile
               WHERE a~ManufacturingOrder = @mfgorder
                 INTO @DATA(filled_details).

           DATA lt_confirmation TYPE TABLE FOR CREATE i_productionordconfirmationtp.
           DATA lt_matldocitm TYPE TABLE FOR CREATE i_productionordconfirmationtp\_prodnordconfmatldocitm.
           FIELD-SYMBOLS <ls_matldocitm> LIKE LINE OF lt_matldocitm.
           DATA lt_target LIKE <ls_matldocitm>-%target.

           " read proposals and corresponding times for given quantity
           READ ENTITIES OF i_productionordconfirmationtp
            ENTITY productionorderconfirmation
            EXECUTE getconfproposal
            FROM VALUE #( (
                ConfirmationGroup = filled_details-OperationConfirmation
                %param-ConfirmationYieldQuantity = tot_qty
                %param-OrderOperation = filled_details-ManufacturingOrderOperation_2
                %param-Sequence = filled_details-ManufacturingOrderSequence
             ) )
            RESULT DATA(lt_confproposal)
            REPORTED DATA(lt_reported_conf).

           LOOP AT lt_confproposal ASSIGNING FIELD-SYMBOL(<ls_confproposal>).
             APPEND INITIAL LINE TO lt_confirmation ASSIGNING FIELD-SYMBOL(<ls_confirmation>).
             <ls_confirmation>-%cid = zcl_uniqidgen=>getcid( ).
             <ls_confirmation>-%data = CORRESPONDING #( <ls_confproposal>-%param ).
             <ls_confirmation>-%data-WorkCenter = filled_details-workcenter.
             <ls_confirmation>-PostingDate = lv_req_body-postingdate.
             <ls_confirmation>-ConfirmationYieldQuantity = tot_qty.
             <ls_confirmation>-OrderOperation = filled_details-ManufacturingOrderOperation_2.

           ENDLOOP.

           MODIFY ENTITIES OF i_productionordconfirmationtp
            ENTITY productionorderconfirmation
            CREATE FROM lt_confirmation
            MAPPED DATA(lt_mapped1)
            FAILED DATA(lt_failed1)
            REPORTED DATA(lt_reported1).



           IF lt_failed IS INITIAL.
             COMMIT ENTITIES BEGIN
                RESPONSE OF i_productionordconfirmationtp
                FAILED DATA(ls_save_failed)
                REPORTED DATA(ls_save_reported).
             IF ls_save_failed IS INITIAL AND lines( lt_mapped1-productionorderconfirmation ) > 0.
               LOOP AT lt_mapped1-productionorderconfirmation ASSIGNING FIELD-SYMBOL(<fs_migo1>).
                 lv_res_body-IsSuccess = 'true'.
               ENDLOOP.
             ELSE.
               ROLLBACK ENTITIES.
             ENDIF.
             COMMIT ENTITIES END.
           ENDIF.

           IF lv_res_body-IsSuccess NE 'true'.

             IF lines( ls_save_reported-productionorderconfirmation ) > 0.
               lv_error = |Error: { sy-msgid } { sy-msgno }|.
             ENDIF.

             LOOP AT ls_save_reported-productionorderconfirmation ASSIGNING FIELD-SYMBOL(<fs_error3>).
               lv_error =  |Error: { <fs_error3>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT ls_save_reported-prodorderconfmatldocitem ASSIGNING FIELD-SYMBOL(<fs_error4>).
               lv_error =  |Error: { <fs_error4>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT lt_reported1-prodorderconfmatldocitem ASSIGNING FIELD-SYMBOL(<fs_error5>).
               lv_error = |Error: { <fs_error5>-%msg->if_message~get_text( ) } |.
             ENDLOOP.

             LOOP AT lt_reported1-productionorderconfirmation ASSIGNING FIELD-SYMBOL(<fs_error6>).
               lv_error =  |Error: { <fs_error6>-%msg->if_message~get_text( ) } |.
             ENDLOOP.
           ENDIF.
           lv_res_body-errormessage = lv_error.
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
