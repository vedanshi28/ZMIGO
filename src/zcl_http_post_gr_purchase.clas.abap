CLASS zcl_http_post_gr_purchase DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.

    INTERFACES if_http_service_extension.

    TYPES: BEGIN OF ty_prod_item,
             Material          TYPE c LENGTH 18,
             ProductName       TYPE string,
             Plant             TYPE werks_d,
             Quantity          TYPE p LENGTH 8 DECIMALS 3,
             Unit              TYPE string,
             Batch             TYPE charg_d,
             MoveType          TYPE string,
             Location          TYPE lgort_d,
             PurchaseOrder     TYPE ebeln,
             PurchaseOrderItem TYPE ebelp,
             convertedquantity TYPE menge_d,
             alternativeunit   TYPE meins,
             index             TYPE i,
           END OF ty_prod_item.

    TYPES: tt_prod_items TYPE STANDARD TABLE OF ty_prod_item WITH DEFAULT KEY.

    TYPES: BEGIN OF ty_req,
             PostingDate   TYPE d,
             DocumentDate  TYPE d,
             HeaderText    TYPE string,
             PurchaseOrder TYPE ebeln,
             proditems     TYPE tt_prod_items,
           END OF ty_req.

    TYPES: BEGIN OF ty_res,
             MaterialDocument     TYPE mblnr,
             MaterialDocumentYear TYPE gjahr,
             ErrorMessage         TYPE string,
             IsSuccess            TYPE string,
           END OF ty_res.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_HTTP_POST_GR_PURCHASE IMPLEMENTATION.


  METHOD if_http_service_extension~handle_request.
    CASE request->get_method( ).
      WHEN CONV string( if_web_http_client=>post ).

        DATA: lv_req   TYPE ty_req,
              lv_res   TYPE ty_res,
              lv_error TYPE string.

        DATA(lv_body) = request->get_text( ).

        /ui2/cl_json=>deserialize(
          EXPORTING json = lv_body
          CHANGING  data = lv_req
        ).

        TRY.
            DATA(lv_migocid) = zcl_uniqidgen=>getCID( ).

            LOOP AT lv_req-proditems INTO DATA(ls_item).

              " Normalize material
              ls_item-Material = |{ ls_item-Material ALPHA = IN }|.

              if ls_item-unit = 'NOs'.
              ls_item-unit = 'NOS'.
              endIF.

              DATA(purchaseorder) =  |{ ls_item-PurchaseOrder ALPHA = IN }|.
              IF ls_item-PurchaseOrderItem IS INITIAL.
                SELECT SINGLE
                  PurchaseOrderItem
                FROM I_PurchaseOrderItemAPI01
                WHERE PurchaseOrder = @purchaseorder
                  AND Material      = @ls_item-Material
                INTO @ls_item-PurchaseOrderItem.
              ENDIF.

              MODIFY lv_req-proditems FROM ls_item.
            ENDLOOP.

            MODIFY ENTITIES OF i_materialdocumenttp
            ENTITY materialdocument
            CREATE FROM VALUE #( (
                %cid                       = lv_migocid
                PostingDate                = lv_req-PostingDate
                DocumentDate               = lv_req-DocumentDate
                GoodsMovementCode          = '01'
                MaterialDocumentHeaderText = lv_req-HeaderText
                %control = VALUE #(
                    PostingDate                = cl_abap_behv=>flag_changed
                    DocumentDate               = cl_abap_behv=>flag_changed
                    GoodsMovementCode          = cl_abap_behv=>flag_changed
                    MaterialDocumentHeaderText = cl_abap_behv=>flag_changed
                )
            ) )
            CREATE BY \_materialdocumentitem
            FROM VALUE #( (
                %cid_ref = lv_migocid
                %target  = VALUE #(
                  FOR ls_line IN lv_req-proditems INDEX INTO i (
                    %cid                     = |{ lv_migocid }{ i WIDTH = 3 ALIGN = RIGHT PAD = '0' }|
                    Plant                    = ls_line-Plant
                    Material                 = ls_line-Material
                    GoodsMovementType        = ls_line-MoveType
                    StorageLocation          = ls_line-Location
                    Batch                    = ls_line-Batch
                    QuantityInEntryUnit      = ls_line-Quantity
                    EntryUnit                = ls_line-Unit
                    MaterialDocumentItemText = |{ ls_line-convertedquantity } { ls_line-alternativeunit }|
                    PurchaseOrder            = |{ ls_line-PurchaseOrder ALPHA = IN }|
                    PurchaseOrderItem        = ls_line-PurchaseOrderItem
                    GoodsMovementRefDocType  = 'B'
                    %control = VALUE #(
                        Plant                    = cl_abap_behv=>flag_changed
                        Material                 = cl_abap_behv=>flag_changed
                        GoodsMovementType        = cl_abap_behv=>flag_changed
                        StorageLocation          = cl_abap_behv=>flag_changed
                        Batch                    = cl_abap_behv=>flag_changed
                        QuantityInEntryUnit      = cl_abap_behv=>flag_changed
                        EntryUnit                = cl_abap_behv=>flag_changed
                        PurchaseOrder            = cl_abap_behv=>flag_changed
                        PurchaseOrderItem        = cl_abap_behv=>flag_changed
                        GoodsMovementRefDocType  = cl_abap_behv=>flag_changed
                        MaterialDocumentItemText = cl_abap_behv=>flag_changed
                    )
                  )
                )
            ) )
            MAPPED   DATA(ls_mapped)
            FAILED   DATA(ls_failed)
            REPORTED DATA(ls_reported).

            IF ls_failed IS INITIAL.

              COMMIT ENTITIES BEGIN
              RESPONSE OF i_materialdocumenttp
              FAILED   DATA(lt_commit_failed)
              REPORTED DATA(lt_commit_reported).

              IF lt_commit_failed IS INITIAL
                AND lines( ls_mapped-materialdocument ) > 0.

                LOOP AT ls_mapped-materialdocument
                  ASSIGNING FIELD-SYMBOL(<fs_doc>).
                  CONVERT KEY OF i_materialdocumenttp
                    FROM <fs_doc>-%pid TO <fs_doc>-%key.
                  lv_res-MaterialDocument     = <fs_doc>-%key-MaterialDocument.
                  lv_res-MaterialDocumentYear = <fs_doc>-%key-MaterialDocumentYear.
                  lv_res-IsSuccess            = 'true'.
                ENDLOOP.

              ELSE.
                ROLLBACK ENTITIES.
              ENDIF.

              COMMIT ENTITIES END.

            ELSE.
              ROLLBACK ENTITIES.
            ENDIF.

            IF lv_res-MaterialDocument IS INITIAL.

              LOOP AT ls_reported-materialdocumentitem
                ASSIGNING FIELD-SYMBOL(<fs_e1>).
                lv_error = | { <fs_e1>-%msg->if_message~get_text( ) }|.
              ENDLOOP.

              IF lv_error IS INITIAL.
                LOOP AT lt_commit_reported-materialdocument
                  ASSIGNING FIELD-SYMBOL(<fs_e2>).
                  lv_error = | { <fs_e2>-%msg->if_message~get_text( ) }|.
                ENDLOOP.
              ENDIF.

              IF lv_error IS INITIAL.
                LOOP AT lt_commit_reported-materialdocumentitem
                  ASSIGNING FIELD-SYMBOL(<fs_e3>).
                  lv_error = | { <fs_e3>-%msg->if_message~get_text( ) }|.
                ENDLOOP.
              ENDIF.

              lv_res-IsSuccess    = 'false'.
              lv_res-ErrorMessage = lv_error.
            ENDIF.

          CATCH cx_root INTO DATA(lx_err).
            lv_res-IsSuccess    = 'false'.
            lv_res-ErrorMessage = lx_err->get_text( ).
        ENDTRY.

        DATA(lv_json) = xco_cp_json=>data->from_abap( lv_res )->to_string( ).
        REPLACE ALL OCCURRENCES OF '"MATERIALDOCUMENT"'     IN lv_json WITH '"MaterialDocument"'.
        REPLACE ALL OCCURRENCES OF '"MATERIALDOCUMENTYEAR"' IN lv_json WITH '"MaterialDocumentYear"'.
        REPLACE ALL OCCURRENCES OF '"ERRORMESSAGE"'         IN lv_json WITH '"ErrorMessage"'.
        REPLACE ALL OCCURRENCES OF '"ISSUCCESS"'            IN lv_json WITH '"IsSuccess"'.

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
