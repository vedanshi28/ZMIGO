CLASS ZCL_HTTP_SAVE_BATCH_CHARC DEFINITION
  PUBLIC
  CREATE PUBLIC.

PUBLIC SECTION.

  INTERFACES if_http_service_extension.

  TYPES: BEGIN OF ty_charc_item,
           Material         TYPE c LENGTH 18,
           Batch            TYPE charg_d,
           CharcInternalID  TYPE string,
           Characteristic   TYPE string,
           CharcDescription TYPE string,
           CharcValue       TYPE string,
         END OF ty_charc_item.

  TYPES: tt_charc TYPE STANDARD TABLE OF ty_charc_item WITH DEFAULT KEY.

  TYPES: BEGIN OF ty_req,
           BatchClassifications TYPE tt_charc,
         END OF ty_req.

  TYPES: BEGIN OF ty_res,
           IsSuccess    TYPE string,
           ErrorMessage TYPE string,
         END OF ty_res.

PROTECTED SECTION.
PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_HTTP_SAVE_BATCH_CHARC IMPLEMENTATION.


  METHOD if_http_service_extension~handle_request.
    CASE request->get_method( ).
      WHEN CONV string( if_web_http_client=>post ).

        DATA: lv_req   TYPE ty_req,
              lv_res   TYPE ty_res,
              lv_error TYPE string.

        " Local work variables declared upfront to avoid DATA() inside LOOP
        DATA: lv_material    TYPE c LENGTH 18,
              lv_batch       TYPE charg_d.

        DATA: BEGIN OF lv_char_meta,
                CharcInternalID       TYPE string,
                BatchIdentifyingPlant TYPE string,
                CharcDataType         TYPE string,
              END OF lv_char_meta.

        DATA: BEGIN OF lv_val_check,
                ClfnCharcValuePositionNumber TYPE string,
                ValueBatch                   TYPE charg_d,
              END OF lv_val_check.

        DATA: lt_mapped        TYPE TABLE OF REF TO data,
              lt_reported_msg  TYPE string,
              lv_commit_failed TYPE abap_bool.

        DATA(lv_body) = request->get_text( ).

        /ui2/cl_json=>deserialize(
          EXPORTING json = lv_body
          CHANGING  data = lv_req
        ).

        TRY.
            LOOP AT lv_req-BatchClassifications INTO DATA(ls_charc).

              " ── 1. Skip empty values ──────────────────────────────────
              IF ls_charc-CharcValue IS INITIAL
              OR ls_charc-CharcValue = ''
              OR ls_charc-CharcValue = ' '.
                CONTINUE.
              ENDIF.

              " ── 2. Normalize material ──────────────────────────────────
              lv_material = |{ ls_charc-Material ALPHA = IN }|.
              lv_batch    = ls_charc-Batch.

              " ── 3. Fetch characteristic metadata ──────────────────────
              CLEAR lv_char_meta.
              SELECT SINGLE
                a~CharcInternalID,
                a~BatchIdentifyingPlant,
                b~CharcDataType
              FROM I_BatchCharacteristicTP_2 AS a
              LEFT JOIN I_ClfnCharacteristic AS b
                ON a~CharcInternalID = b~CharcInternalID
              WHERE a~Material        = @lv_material
                AND a~Batch          = @lv_batch
                AND a~CharcInternalID = @ls_charc-CharcInternalID
              INTO @lv_char_meta
              PRIVILEGED ACCESS.

              IF lv_char_meta-CharcInternalID IS INITIAL.
                CONTINUE.
              ENDIF.

              " ── 4. Check if value record exists ───────────────────────
              CLEAR lv_val_check.
              SELECT SINGLE
                v~ClfnCharcValuePositionNumber,
                v~Batch AS ValueBatch
              FROM I_BatchCharacteristicValueTP_2 AS v
              WHERE v~Material               = @lv_material
                AND v~Batch                 = @lv_batch
                AND v~BatchIdentifyingPlant  = @lv_char_meta-BatchIdentifyingPlant
                AND v~CharcInternalID       = @ls_charc-CharcInternalID
              INTO @lv_val_check
              PRIVILEGED ACCESS.

              " ── 5. UPDATE or CREATE ────────────────────────────────────
              IF lv_val_check-ValueBatch IS NOT INITIAL.

                " ════ UPDATE ════
                CASE lv_char_meta-CharcDataType.

                  WHEN 'CHAR'.
                    MODIFY ENTITY I_BatchCharacteristicValueTP_2
                      UPDATE FIELDS ( CharcValue )
                      WITH VALUE #( (
                          Batch                        = lv_batch
                          Material                     = lv_material
                          BatchIdentifyingPlant        = lv_char_meta-BatchIdentifyingPlant
                          CharcInternalID              = ls_charc-CharcInternalID
                          ClfnCharcValuePositionNumber = lv_val_check-ClfnCharcValuePositionNumber
                          CharcValue                   = ls_charc-CharcValue
                          %control = VALUE #( CharcValue = cl_abap_behv=>flag_changed )
                      ) )
                      MAPPED   DATA(lt_mapped_u)
                      REPORTED DATA(lt_reported_u)
                      FAILED   DATA(lt_failed_u).

                    IF lt_failed_u IS NOT INITIAL.
                      ROLLBACK ENTITIES.
                      LOOP AT lt_reported_u-batchcharacteristicvalue
                        ASSIGNING FIELD-SYMBOL(<e_u1>).
                        lv_error = | { <e_u1>-%msg->if_message~get_text( ) }|.
                      ENDLOOP.
                      CONTINUE.
                    ENDIF.

                  WHEN 'NUM'.
                    MODIFY ENTITY I_BatchCharacteristicValueTP_2
                      UPDATE FIELDS ( CharcFromNumericValue )
                      WITH VALUE #( (
                          Batch                        = lv_batch
                          Material                     = lv_material
                          BatchIdentifyingPlant        = lv_char_meta-BatchIdentifyingPlant
                          CharcInternalID              = ls_charc-CharcInternalID
                          ClfnCharcValuePositionNumber = lv_val_check-ClfnCharcValuePositionNumber
                          CharcFromNumericValue        = ls_charc-CharcValue
                          %control = VALUE #( CharcFromNumericValue = cl_abap_behv=>flag_changed )
                      ) )
                      MAPPED   DATA(lt_mapped_un)
                      REPORTED DATA(lt_reported_un)
                      FAILED   DATA(lt_failed_un).

                    IF lt_failed_un IS NOT INITIAL.
                      ROLLBACK ENTITIES.
                      LOOP AT lt_reported_un-batchcharacteristicvalue
                        ASSIGNING FIELD-SYMBOL(<e_un1>).
                        lv_error = | { <e_un1>-%msg->if_message~get_text( ) }|.
                      ENDLOOP.
                      CONTINUE.
                    ENDIF.

                  WHEN 'DATE'.
                    MODIFY ENTITY I_BatchCharacteristicValueTP_2
                      UPDATE FIELDS ( CharcFromDate )
                      WITH VALUE #( (
                          Batch                        = lv_batch
                          Material                     = lv_material
                          BatchIdentifyingPlant        = lv_char_meta-BatchIdentifyingPlant
                          CharcInternalID              = ls_charc-CharcInternalID
                          ClfnCharcValuePositionNumber = lv_val_check-ClfnCharcValuePositionNumber
                          CharcFromDate                = ls_charc-CharcValue
                          %control = VALUE #( CharcFromDate = cl_abap_behv=>flag_changed )
                      ) )
                      MAPPED   DATA(lt_mapped_ud)
                      REPORTED DATA(lt_reported_ud)
                      FAILED   DATA(lt_failed_ud).

                    IF lt_failed_ud IS NOT INITIAL.
                      ROLLBACK ENTITIES.
                      LOOP AT lt_reported_ud-batchcharacteristicvalue
                        ASSIGNING FIELD-SYMBOL(<e_ud1>).
                        lv_error = | { <e_ud1>-%msg->if_message~get_text( ) }|.
                      ENDLOOP.
                      CONTINUE.
                    ENDIF.

                ENDCASE.

              ELSE.

                " ════ CREATE ════
                CASE lv_char_meta-CharcDataType.

                  WHEN 'CHAR'.
                    MODIFY ENTITY I_BatchCharacteristicTP_2
                      CREATE BY \_BatchCharacteristicValueTP
                      FIELDS ( Batch Material BatchIdentifyingPlant CharcInternalID
                               CharcValueIntervalType CharcValue )
                      AUTO FILL CID
                      WITH VALUE #( (
                          Batch                 = lv_batch
                          Material              = lv_material
                          BatchIdentifyingPlant = lv_char_meta-BatchIdentifyingPlant
                          CharcInternalID       = ls_charc-CharcInternalID
                          %target = VALUE #( (
                              CharcValueIntervalType = '1'
                              CharcValue             = ls_charc-CharcValue
                              %control = VALUE #(
                                  CharcValueIntervalType = cl_abap_behv=>flag_changed
                                  CharcValue             = cl_abap_behv=>flag_changed
                              )
                          ) )
                      ) )
                      MAPPED   DATA(lt_mapped_cc)
                      REPORTED DATA(lt_reported_cc)
                      FAILED   DATA(lt_failed_cc).

                    IF lt_failed_cc IS NOT INITIAL.
                      ROLLBACK ENTITIES.
                      LOOP AT lt_reported_cc-batchcharacteristic
                        ASSIGNING FIELD-SYMBOL(<e_cc1>).
                        lv_error = | { <e_cc1>-%msg->if_message~get_text( ) }|.
                      ENDLOOP.
                      CONTINUE.
                    ENDIF.

                  WHEN 'NUM'.
                    MODIFY ENTITY I_BatchCharacteristicTP_2
                      CREATE BY \_BatchCharacteristicValueTP
                      FIELDS ( Batch Material BatchIdentifyingPlant CharcInternalID
                               CharcValueIntervalType CharcFromNumericValue )
                      AUTO FILL CID
                      WITH VALUE #( (
                          Batch                 = lv_batch
                          Material              = lv_material
                          BatchIdentifyingPlant = lv_char_meta-BatchIdentifyingPlant
                          CharcInternalID       = ls_charc-CharcInternalID
                          %target = VALUE #( (
                              CharcValueIntervalType = '1'
                              CharcFromNumericValue   = ls_charc-CharcValue
                              %control = VALUE #(
                                  CharcValueIntervalType = cl_abap_behv=>flag_changed
                                  CharcFromNumericValue   = cl_abap_behv=>flag_changed
                              )
                          ) )
                      ) )
                      MAPPED   DATA(lt_mapped_cn)
                      REPORTED DATA(lt_reported_cn)
                      FAILED   DATA(lt_failed_cn).

                    IF lt_failed_cn IS NOT INITIAL.
                      ROLLBACK ENTITIES.
                      LOOP AT lt_reported_cn-batchcharacteristic
                        ASSIGNING FIELD-SYMBOL(<e_cn1>).
                        lv_error = | { <e_cn1>-%msg->if_message~get_text( ) }|.
                      ENDLOOP.
                      CONTINUE.
                    ENDIF.

                  WHEN 'DATE'.
                    MODIFY ENTITY I_BatchCharacteristicTP_2
                      CREATE BY \_BatchCharacteristicValueTP
                      FIELDS ( Batch Material BatchIdentifyingPlant CharcInternalID
                               CharcValueIntervalType CharcFromDate )
                      AUTO FILL CID
                      WITH VALUE #( (
                          Batch                 = lv_batch
                          Material              = lv_material
                          BatchIdentifyingPlant = lv_char_meta-BatchIdentifyingPlant
                          CharcInternalID       = ls_charc-CharcInternalID
                          %target = VALUE #( (
                              CharcValueIntervalType = '1'
                              CharcFromDate          = ls_charc-CharcValue
                              %control = VALUE #(
                                  CharcValueIntervalType = cl_abap_behv=>flag_changed
                                  CharcFromDate          = cl_abap_behv=>flag_changed
                              )
                          ) )
                      ) )
                      MAPPED   DATA(lt_mapped_cd)
                      REPORTED DATA(lt_reported_cd)
                      FAILED   DATA(lt_failed_cd).

                    IF lt_failed_cd IS NOT INITIAL.
                      ROLLBACK ENTITIES.
                      LOOP AT lt_reported_cd-batchcharacteristic
                        ASSIGNING FIELD-SYMBOL(<e_cd1>).
                        lv_error = | { <e_cd1>-%msg->if_message~get_text( ) }|.
                      ENDLOOP.
                      CONTINUE.
                    ENDIF.

                ENDCASE.
              ENDIF.

              " ── 6. Commit per characteristic ──────────────────────────
              COMMIT ENTITIES RESPONSES
                FAILED   DATA(lt_cf)
                REPORTED DATA(lt_cr).

              IF lt_cf IS NOT INITIAL.
                ROLLBACK ENTITIES.
                lv_error = |Commit failed for Batch { lv_batch } CharcID { ls_charc-CharcInternalID }|.
              ENDIF.

              CLEAR: lv_char_meta, lv_val_check, lv_material, lv_batch, lt_cf, lt_cr.

            ENDLOOP.

            lv_res-IsSuccess    = 'true'.
            lv_res-ErrorMessage = lv_error.

          CATCH cx_root INTO DATA(lx_err).
            lv_res-IsSuccess    = 'false'.
            lv_res-ErrorMessage = lx_err->get_text( ).
        ENDTRY.

        DATA(lv_json) = xco_cp_json=>data->from_abap( lv_res )->to_string( ).
        REPLACE ALL OCCURRENCES OF '"ISSUCCESS"'    IN lv_json WITH '"IsSuccess"'.
        REPLACE ALL OCCURRENCES OF '"ERRORMESSAGE"' IN lv_json WITH '"ErrorMessage"'.

        response->set_status( i_code = 200 i_reason = 'OK' ).
        response->set_text( lv_json ).
        response->set_header_field(
          i_name  = 'Content-Type'
          i_value = 'application/json' ).

      WHEN OTHERS.
        response->set_status( i_code = 405 i_reason = 'Method Not Allowed' ).
        response->set_text( 'Only POST method is supported' ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
